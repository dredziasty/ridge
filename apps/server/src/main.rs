mod admin;
mod auth;
mod dem;
mod demo;
mod error;
mod health;
mod jobs;
mod photos;
mod places;
mod presets;
mod realtime;
mod releases;
mod routes;
mod routing;
mod state;
mod storage;
mod telemetry;
mod tiles;

use auth::{
    AuthConfig, AuthLifecycleEvent, AuthLifecycleHook, AuthState, OidcClient, OnAdminLoginHook,
};
use axum::{
    Router,
    extract::Request,
    http::{HeaderValue, header},
    middleware::{self, Next},
    response::Response,
};
use dem::{DemConfig, DemService};
use jobs::{JobConfig, JobQueue, JobRunner};
use photos::{PhotoConfig, PhotoProcessJobHandler, PhotoProcessor};
use realtime::{
    EVENT_ADMIN_USERS_CHANGED, EVENT_DB_STATS_CHANGED, EVENT_USER_MAP_SETTINGS_CHANGED,
    RealtimeHub, SessionRevokedReason,
};
use releases::ReleaseConfig;
use ridge_cache::{CacheConfig, TieredTileCache};
use ridge_core::RidgeCore;
use routes::ExportConcurrencyLimiter;
use sqlx::postgres::PgPoolOptions;
use state::AppState;
use std::sync::Arc;
use storage::{LocalPhotoStorage, LocalReleaseStorage, PhotoStorage, ReleaseStorage};
use telemetry::{TelemetryConfig, WebTelemetryService};
use tracing::info;

#[tokio::main]
async fn main() {
    dotenvy::dotenv().ok();

    let telemetry_config = TelemetryConfig::from_env();
    let telemetry_guard = telemetry::init(&telemetry_config);
    let web_telemetry = Arc::new(WebTelemetryService::from_config(&telemetry_config));

    let database_url =
        std::env::var("DATABASE_URL").expect("DATABASE_URL must be set in .env or environment");

    let auth_config = AuthConfig::from_env().unwrap_or_else(|err| {
        panic!("OIDC auth configuration error: {err}");
    });
    let demo_config =
        demo::DemoConfig::from_env(auth_config.cookie_secure, auth_config.trust_proxy)
            .unwrap_or_else(|err| panic!("Demo configuration error: {err}"));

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
    let trail_tiles = Arc::new(tiles::TrailTilesService::open_from_env().await);

    let db_for_metrics = db.clone();
    let cache_for_metrics = Arc::clone(&tile_cache);
    telemetry::metrics::register_runtime_gauges(
        move || (u64::from(db_for_metrics.size()), db_for_metrics.num_idle() as u64),
        move || cache_for_metrics.ram_snapshot(),
    );

    let oidc = Arc::new(OidcClient::new(auth_config.clone()));
    let export_limiter = Arc::new(ExportConcurrencyLimiter::from_env());
    let photo_config = Arc::new(PhotoConfig::from_env());
    info!(
        dir = %photo_config.storage_dir.display(),
        max_upload_mb = photo_config.max_upload_bytes / (1024 * 1024),
        max_dim = photo_config.max_dim,
        thumb_dim = photo_config.thumb_dim,
        store_original = photo_config.store_original,
        "Photo storage configured"
    );
    let photo_storage: Arc<dyn PhotoStorage> =
        Arc::new(LocalPhotoStorage::new(photo_config.storage_dir.clone()));
    let release_config = Arc::new(ReleaseConfig::from_env());
    info!(
        dir = %release_config.storage_dir.display(),
        max_upload_mb = release_config.max_upload_mb(),
        upload_token_enabled = release_config.upload_token.is_some(),
        "Mobile release storage configured"
    );
    let release_storage: Arc<dyn ReleaseStorage> =
        Arc::new(LocalReleaseStorage::new(release_config.storage_dir.clone()));
    let photo_processor = Arc::new(PhotoProcessor::new((*photo_config).clone()));
    let job_queue = Arc::new(JobQueue::new(db.clone()));
    let realtime = Arc::new(RealtimeHub::new());
    let job_config = JobConfig::from_env();
    let (job_shutdown_tx, job_shutdown_rx) = tokio::sync::watch::channel(false);
    let job_tasks = JobRunner::new(Arc::clone(&job_queue), job_config)
        .register(Arc::new(PhotoProcessJobHandler::new(
            db.clone(),
            Arc::clone(&photo_storage),
            photo_processor,
            Arc::clone(&realtime),
        )))
        .start(job_shutdown_rx)
        .await;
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

    let realtime_for_auth = Arc::clone(&realtime);
    let on_auth_lifecycle: AuthLifecycleHook = Arc::new(move |event| match event {
        AuthLifecycleEvent::UserLoggedIn => {
            realtime_for_auth.notify_admins(EVENT_ADMIN_USERS_CHANGED);
            realtime_for_auth.notify_admins(EVENT_DB_STATS_CHANGED);
        }
        AuthLifecycleEvent::UserLoggedOut => {
            realtime_for_auth.notify_admins(EVENT_ADMIN_USERS_CHANGED);
        }
        AuthLifecycleEvent::BackchannelLogout { user_id } => {
            realtime_for_auth
                .revoke_user_sessions(user_id, SessionRevokedReason::BackchannelLogout);
            realtime_for_auth.notify_admins(EVENT_ADMIN_USERS_CHANGED);
        }
        AuthLifecycleEvent::MapSettingsChanged {
            user_id,
            origin_client_id,
        } => {
            realtime_for_auth.notify_users_excluding(
                vec![user_id],
                origin_client_id.as_deref(),
                EVENT_USER_MAP_SETTINGS_CHANGED,
            );
        }
    });

    let auth_state = AuthState {
        db: db.clone(),
        config: auth_config,
        oidc,
        on_admin_login: Some(on_admin_login),
        on_lifecycle: Some(on_auth_lifecycle),
    };

    let cache_for_shutdown = Arc::clone(&tile_cache);
    let state = AppState {
        core,
        db,
        tile_cache,
        dem,
        auth_state: auth_state.clone(),
        photo_storage,
        release_storage,
        job_queue,
        realtime,
    };

    let admin_routes = Router::new()
        .merge(admin::router(Arc::clone(&photo_config)))
        .merge(tiles::admin_router())
        .layer(middleware::from_fn(auth::require_admin));

    let authenticated_routes = Router::new()
        .merge(auth::authenticated_router())
        .merge(telemetry::authenticated_router(Arc::clone(&web_telemetry)))
        .merge(realtime::router())
        .merge(routing::router())
        .merge(routes::router(Arc::clone(&export_limiter)))
        .merge(photos::router(photo_config))
        .merge(places::router())
        .merge(presets::router(export_limiter))
        .merge(tiles::user_router(trail_tiles))
        .merge(releases::user_router())
        .merge(admin_routes)
        .layer(middleware::from_fn_with_state(
            auth_state.clone(),
            auth::require_auth,
        ));

    let mut app = Router::new()
        .merge(health::router())
        .merge(telemetry::public_router(web_telemetry))
        .merge(auth::public_router())
        .merge(releases::admin_router(release_config, auth_state))
        .merge(authenticated_routes);

    if demo_config.enabled {
        info!(
            max_routing_distance_km = demo_config.max_routing_distance_km,
            max_terrain_span_km = demo_config.max_terrain_span_km,
            max_concurrent = demo_config.max_concurrent,
            "Stateless demo API enabled on /demo/*"
        );
        app = app.merge(demo::router(Arc::new(demo::DemoService::new(demo_config))));
    }

    let app = app
        .route_layer(middleware::from_fn(
            telemetry::record_matched_route_middleware,
        ))
        .layer(middleware::from_fn(security_headers))
        .layer(middleware::from_fn(telemetry::http_telemetry_middleware))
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
    axum::serve(
        listener,
        app.into_make_service_with_connect_info::<std::net::SocketAddr>(),
    )
    .with_graceful_shutdown(shutdown_signal())
    .await
    .unwrap();

    info!("Stopping background job workers...");
    let _ = job_shutdown_tx.send(true);
    for handle in job_tasks {
        let _ = handle.await;
    }

    info!("Flushing pending tile cache writes before shutdown...");
    cache_for_shutdown.flush().await;
    info!("ridge-server shutdown complete");
    telemetry_guard.shutdown();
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
