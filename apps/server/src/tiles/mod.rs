pub mod dto;
pub mod error;
mod handler;
mod repo;
mod service;

pub use service::sync_allowed_hosts;

use crate::state::AppState;
use axum::{
    Router,
    routing::{get, post, put},
};

pub fn user_router() -> Router<AppState> {
    Router::new()
        .route("/tiles", get(handler::proxy_tile))
        .route("/tiles/providers", get(handler::get_providers))
}

pub fn admin_router() -> Router<AppState> {
    Router::new()
        .route(
            "/tiles/cache",
            get(handler::cache_stats).delete(handler::clear_cache),
        )
        .route("/tiles/providers", post(handler::create_provider))
        .route(
            "/tiles/providers/{id}",
            put(handler::update_provider)
                .patch(handler::toggle_provider)
                .delete(handler::delete_provider),
        )
}
