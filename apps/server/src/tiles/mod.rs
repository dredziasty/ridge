pub mod dto;
pub mod error;
mod handler;
mod repo;
mod service;
pub mod trails;

pub use service::sync_allowed_hosts;
pub use trails::TrailTilesService;

use crate::state::AppState;
use axum::{
    Extension, Router,
    routing::{get, post, put},
};
use std::sync::Arc;

pub fn user_router(trail_tiles: Arc<TrailTilesService>) -> Router<AppState> {
    Router::new()
        .route("/tiles", get(handler::proxy_tile))
        .route("/tiles/providers", get(handler::get_providers))
        .route(
            "/tiles/trails/{z}/{x}/{y_pbf}",
            get(handler::get_trail_tile),
        )
        .layer(Extension(trail_tiles))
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
