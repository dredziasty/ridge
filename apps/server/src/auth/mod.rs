pub mod config;
pub mod cookies;
pub mod crypto;
pub mod dto;
pub mod error;
mod handler;
pub mod middleware;
mod mobile_handler;
pub mod model;
pub mod oidc;
mod repo;
pub mod service;
pub mod state;

pub use config::AuthConfig;
pub use middleware::{AuthUser, require_admin, require_auth};
pub use model::{AuthLifecycleEvent, AuthLifecycleHook, CurrentUser, OnAdminLoginHook};
pub use oidc::OidcClient;
pub use state::AuthState;

use axum::{
    Router,
    extract::{DefaultBodyLimit, FromRef},
    routing::{get, post, put},
};
use sqlx::PgPool;
use std::time::Duration;

pub fn public_router<S>() -> Router<S>
where
    S: Clone + Send + Sync + 'static,
    AuthState: FromRef<S>,
{
    Router::new()
        .route("/auth/status", get(handler::auth_status))
        .route(
            "/auth/login",
            get(handler::login)
                .post(handler::login_post)
                .layer(DefaultBodyLimit::max(4 * 1024)),
        )
        .route("/auth/callback", get(handler::callback))
        .route("/auth/mobile/login", get(mobile_handler::mobile_login))
        .route(
            "/auth/mobile/exchange",
            post(mobile_handler::mobile_exchange).layer(DefaultBodyLimit::max(4 * 1024)),
        )
        .route("/auth/logout", post(handler::logout))
        .route(
            "/auth/backchannel-logout",
            post(handler::backchannel_logout),
        )
}

pub fn authenticated_router<S>() -> Router<S>
where
    S: Clone + Send + Sync + 'static,
    PgPool: FromRef<S>,
    AuthState: FromRef<S>,
{
    Router::new()
        .route("/auth/me", get(handler::me))
        .route(
            "/auth/me/map-settings",
            put(handler::update_map_settings)
                .patch(handler::patch_map_settings)
                .layer(DefaultBodyLimit::max(8 * 1024)),
        )
        .route("/users", get(handler::list_peer_users))
}

pub fn spawn_cleanup_task(db: PgPool) {
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(Duration::from_secs(6 * 3600));
        loop {
            interval.tick().await;
            match service::cleanup_expired(&db).await {
                Ok(counts)
                    if counts.sessions > 0 || counts.requests > 0 || counts.mobile_codes > 0 =>
                {
                    tracing::debug!(
                        sessions = counts.sessions,
                        requests = counts.requests,
                        mobile_codes = counts.mobile_codes,
                        "Cleaned up expired auth records"
                    );
                }
                Ok(_) => {}
                Err(err) => {
                    tracing::warn!(error = %err, "Failed to clean up expired auth records");
                }
            }
        }
    });
}
