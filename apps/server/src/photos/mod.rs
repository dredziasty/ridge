mod blob_handler;
pub mod config;
pub mod dto;
pub mod error;
mod exif;
mod handler;
mod matcher;
pub mod processor;
mod repo;
mod service;
pub mod worker;

pub use config::PhotoConfig;
pub use processor::PhotoProcessor;
pub use service::get_photo_storage_summary;
pub use worker::PhotoProcessJobHandler;

use crate::state::AppState;
use axum::{
    Extension, Router,
    extract::DefaultBodyLimit,
    routing::{get, patch, post},
};
use std::sync::Arc;

pub fn router(config: Arc<PhotoConfig>) -> Router<AppState> {
    let body_limit = config.max_upload_bytes.saturating_add(1024 * 1024);

    Router::new()
        .route("/routes/photo-counts", get(handler::list_photo_counts))
        .route(
            "/routes/{route_id}/photos",
            get(handler::list_route_photos)
                .post(handler::upload_route_photo)
                .layer(DefaultBodyLimit::max(body_limit)),
        )
        .route(
            "/routes/{route_id}/photos/match-gpx",
            post(handler::match_route_photos),
        )
        .route(
            "/routes/{route_id}/photos/{photo_id}",
            patch(handler::update_route_photo).delete(handler::delete_route_photo),
        )
        .route(
            "/routes/{route_id}/photos/{photo_id}/file",
            get(blob_handler::get_photo_file),
        )
        .route(
            "/routes/{route_id}/photos/{photo_id}/thumb",
            get(blob_handler::get_photo_thumb),
        )
        .route(
            "/routes/{route_id}/photos/{photo_id}/original",
            get(blob_handler::get_photo_original),
        )
        .layer(Extension(config))
}
