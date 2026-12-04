pub mod dto;
pub mod error;
mod handler;
mod repo;
mod service;

use crate::state::AppState;
use axum::{
    Router,
    routing::{get, patch, post},
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/admin/db-stats", get(handler::get_db_stats))
        .route("/admin/users", get(handler::list_users))
        .route("/admin/users/{id}", patch(handler::update_user_active))
        .route(
            "/admin/users/{id}/revoke-sessions",
            post(handler::revoke_user_sessions),
        )
}
