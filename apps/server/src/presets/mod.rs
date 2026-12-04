pub mod dto;
pub mod error;
mod handler;
mod repo;
mod service;

use crate::{routes::ExportConcurrencyLimiter, state::AppState};
use axum::{
    Extension, Router,
    routing::{get, post, put},
};
use std::sync::Arc;

pub fn router(export_limiter: Arc<ExportConcurrencyLimiter>) -> Router<AppState> {
    Router::new()
        .route(
            "/studio/presets",
            get(handler::list_presets).post(handler::create_preset),
        )
        .route(
            "/studio/presets/{id}",
            put(handler::update_preset).delete(handler::delete_preset),
        )
        .route(
            "/studio/tolerance-test",
            post(handler::export_tolerance_test),
        )
        .layer(Extension(export_limiter))
}
