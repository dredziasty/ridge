pub mod dto;
pub mod error;
mod handler;
mod repo;
mod service;

use crate::{photos::PhotoConfig, state::AppState};
use axum::{
    Extension, Router,
    routing::{get, patch, post},
};
use std::sync::Arc;

pub fn router(photo_config: Arc<PhotoConfig>) -> Router<AppState> {
    Router::new()
        .route("/admin/db-stats", get(handler::get_db_stats))
        .route("/admin/photo-stats", get(handler::get_photo_stats))
        .route("/admin/users", get(handler::list_users))
        .route("/admin/users/{id}", patch(handler::update_user_active))
        .route(
            "/admin/users/{id}/revoke-sessions",
            post(handler::revoke_user_sessions),
        )
        .layer(Extension(photo_config))
}
