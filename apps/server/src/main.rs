mod admin;
mod auth;
mod dem;
mod error;
mod health;
mod places;
mod presets;
mod routes;
mod routing;
mod state;
mod tiles;

use auth::{AuthConfig, AuthState, OidcClient, OnAdminLoginHook};
use axum::{
    Router,
    extract::Request,
    http::{HeaderValue, header},
    middleware::{self, Next},
    response::Response,
};
use dem::{DemConfig, DemService};
use ridge_cache::{CacheConfig, TieredTileCache};
use ridge_core::RidgeCore;
use routes::ExportConcurrencyLimiter;
use sqlx::postgres::PgPoolOptions;
use state::AppState;
use std::sync::Arc;
use tower_http::trace::{DefaultOnRequest, DefaultOnResponse, TraceLayer};
use tracing::{Level, info};
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() {
    dotenvy::dotenv().ok();

    let env_filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new("info,ridge_server=debug,ridge_core=debug"));

    tracing_subscriber::fmt().with_env_filter(env_filter).init();

    let database_url =
        std::env::var("DATABASE_URL").expect("DATABASE_URL must be set in .env or environment");

    let auth_config = AuthConfig::from_env().unwrap_or_else(|err| {
        panic!("OIDC auth configuration error: {err}");
    });

    let db = PgPoolOptions::new()
        .max_connections(10)
        .connect(&database_url)
        .await
        .expect("Failed to connect to PostgreSQL");

    let graph_path =
        std::env::var("RIDGE_GRAPH_PATH").unwrap_or_else(|_| "data/poland-trails.bin".to_string());
    let core = Arc::new(RidgeCore::init(&graph_path));

    tiles::sync_allowed_hosts(&db, &core)
        .await
        .expect("Failed to load allowed hosts from PostgreSQL");

    let tile_cache = Arc::new(
        TieredTileCache::open("data/tile_cache.redb", CacheConfig::server_default())
            .expect("Failed to initialize server tile cache"),
    );

    let oidc = Arc::new(OidcClient::new(auth_config.clone()));
    let export_limiter = Arc::new(ExportConcurrencyLimiter::from_env());
    let dem_config = DemConfig::from_env();
    info!(
        default_source = ?dem_config.default_source,
        gugik_timeout_ms = dem_config.gugik_timeout.as_millis() as u64,
        gugik_wcs_timeout_ms = dem_config.gugik_wcs_timeout.as_millis() as u64,
        feather_px = dem_config.feather_px,
        "DEM service configured"
    );
    let dem = Arc::new(DemService::new(
        Arc::clone(&core),
        Arc::clone(&tile_cache),
        dem_config,
    ));

    auth::spawn_cleanup_task(db.clone());

    let db_for_claim = db.clone();
    let on_admin_login: OnAdminLoginHook = Arc::new(move |user_id, username| {
        let db = db_for_claim.clone();
        Box::pin(async move {
            if let Err(err) = routes::claim_orphan_routes(&db, user_id, &username).await {
                tracing::warn!(error = %err, %user_id, "Failed to claim pre-auth routes");
            }
        })
    });

    let auth_state = AuthState {
        db: db.clone(),
        config: auth_config,
        oidc,
        on_admin_login: Some(on_admin_login),
    };

    let cache_for_shutdown = Arc::clone(&tile_cache);
    let state = AppState {
        core,
        db,
        tile_cache,
        dem,
        auth_state: auth_state.clone(),
    };

    let admin_routes = Router::new()
        .merge(admin::router())
        .merge(tiles::admin_router())
        .layer(middleware::from_fn(auth::require_admin));

    let authenticated_routes = Router::new()
        .merge(auth::authenticated_router())
        .merge(routing::router())
        .merge(routes::router(Arc::clone(&export_limiter)))
        .merge(places::router())
        .merge(presets::router(export_limiter))
        .merge(tiles::user_router())
        .merge(admin_routes)
        .layer(middleware::from_fn_with_state(
            auth_state,
            auth::require_auth,
        ));

    let app = Router::new()
        .merge(health::router())
        .merge(auth::public_router())
        .merge(authenticated_routes)
        .layer(middleware::from_fn(security_headers))
        .layer(
            TraceLayer::new_for_http()
                .make_span_with(|req: &Request| {
                    tracing::span!(
                        Level::DEBUG,
                        "http_request",
                        method = %req.method(),
                        path = %req.uri().path(),
                    )
                })
                .on_request(DefaultOnRequest::new().level(Level::DEBUG))
                .on_response(DefaultOnResponse::new().level(Level::DEBUG)),
        )
        .with_state(state);

    let bind_addr =
        std::env::var("RIDGE_BIND_ADDR").unwrap_or_else(|_| "127.0.0.1:3001".to_string());
    let listener = tokio::net::TcpListener::bind(&bind_addr)
        .await
        .unwrap_or_else(|err| panic!("Failed to bind {bind_addr}: {err}"));

    info!(
        addr = %bind_addr,
        oidc_issuer = %std::env::var("RIDGE_OIDC_ISSUER_URL").unwrap_or_default(),
        "ridge-server listening with OIDC SSO enabled"
    );
    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await
        .unwrap();

    info!("Flushing pending tile cache writes before shutdown...");
    cache_for_shutdown.flush().await;
    info!("ridge-server shutdown complete");
}

async fn security_headers(req: Request, next: Next) -> Response {
    let path = req.uri().path().to_string();
    let mut resp = next.run(req).await;
    let headers = resp.headers_mut();
    headers.insert(
        header::X_CONTENT_TYPE_OPTIONS,
        HeaderValue::from_static("nosniff"),
    );
    headers.insert(
        header::X_FRAME_OPTIONS,
        HeaderValue::from_static("DENY"),
    );
    headers.insert(
        header::REFERRER_POLICY,
        HeaderValue::from_static("strict-origin-when-cross-origin"),
    );
    if path.starts_with("/auth/") {
        headers.insert(
            header::CACHE_CONTROL,
            HeaderValue::from_static("no-store"),
        );
        headers.insert(header::PRAGMA, HeaderValue::from_static("no-cache"));
    }
    resp
}

async fn shutdown_signal() {
    let ctrl_c = async {
        let _ = tokio::signal::ctrl_c().await;
    };

    #[cfg(unix)]
    let terminate = async {
        if let Ok(mut sig) =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
        {
            sig.recv().await;
        }
    };

    #[cfg(not(unix))]
    let terminate = std::future::pending::<()>();

    tokio::select! {
        () = ctrl_c => {},
        () = terminate => {},
    }
}
