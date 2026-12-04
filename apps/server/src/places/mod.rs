pub mod dto;
pub mod error;
mod geometry;
mod handler;
mod normalize;
mod repo;
pub mod service;

#[cfg(test)]
mod tests;

use crate::state::AppState;
use axum::{
    Router,
    extract::DefaultBodyLimit,
    routing::{delete, get, post},
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/places/search", get(handler::search_places))
        .route(
            "/places/recent",
            get(handler::list_recent_places)
                .post(handler::record_recent_place)
                .delete(handler::clear_recent_places)
                .layer(DefaultBodyLimit::max(8 * 1024)),
        )
        .route("/places/recent/{place_id}", delete(handler::delete_recent_place))
        .route(
            "/places/along-route",
            post(handler::places_along_route).layer(DefaultBodyLimit::max(16 * 1024 * 1024)),
        )
}
