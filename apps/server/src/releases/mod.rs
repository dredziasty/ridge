mod admin_handler;
mod apk_verify;
pub mod config;
pub mod dto;
pub mod error;
mod entity;
mod handler;
mod repo;
pub mod service;

pub use config::ReleaseConfig;

use crate::{auth::AuthState, state::AppState};
use axum::{
    Extension, Router,
    extract::DefaultBodyLimit,
    middleware,
    routing::{delete, get, patch, post},
};
use std::sync::Arc;

pub fn user_router() -> Router<AppState> {
    Router::new()
        .route("/mobile/releases/latest", get(handler::get_latest_release))
        .route("/mobile/releases", get(handler::list_releases))
        .route(
            "/mobile/releases/latest/download",
            get(handler::download_latest_release),
        )
        .route(
            "/mobile/releases/{release_id}/artifacts/{artifact_id}/download",
            get(handler::download_artifact),
        )
}

pub fn admin_router(config: Arc<ReleaseConfig>, auth_state: AuthState) -> Router<AppState> {
    let upload_body_limit = config.max_upload_bytes.saturating_add(1024 * 1024);

    Router::new()
        .route(
            "/admin/mobile/releases",
            get(admin_handler::list_admin_releases)
                .post(admin_handler::publish_release)
                .layer(DefaultBodyLimit::max(upload_body_limit)),
        )
        .route(
            "/admin/mobile/releases/{release_id}/artifacts",
            post(admin_handler::attach_artifact).layer(DefaultBodyLimit::max(upload_body_limit)),
        )
        .route(
            "/admin/mobile/releases/{release_id}",
            patch(admin_handler::update_release).delete(admin_handler::delete_release),
        )
        .route(
            "/admin/mobile/releases/{release_id}/artifacts/{artifact_id}",
            delete(admin_handler::delete_artifact),
        )
        .layer(middleware::from_fn_with_state(
            auth_state,
            handler::require_deploy_token_for_publish_or_admin,
        ))
        .layer(Extension(config))
}
