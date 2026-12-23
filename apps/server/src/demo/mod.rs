pub mod config;
pub mod dto;
pub mod error;
mod handler;
pub mod rate_limit;
pub mod service;
pub mod turnstile;

#[cfg(test)]
mod tests;

pub use config::DemoConfig;
pub use service::DemoService;

use crate::state::AppState;
use axum::{
    Extension, Router,
    extract::DefaultBodyLimit,
    routing::{get, post},
};
use config::{DEMO_SESSION_MAX_BODY_BYTES, DEMO_TERRAIN_MAX_BODY_BYTES};
use std::sync::Arc;

pub fn router(service: Arc<DemoService>) -> Router<AppState> {
    Router::new()
        .route("/demo/config", get(handler::get_config))
        .route(
            "/demo/session",
            post(handler::create_session).layer(DefaultBodyLimit::max(DEMO_SESSION_MAX_BODY_BYTES)),
        )
        .route("/demo/routing", get(handler::demo_routing))
        .route(
            "/demo/terrain",
            post(handler::demo_terrain).layer(DefaultBodyLimit::max(DEMO_TERRAIN_MAX_BODY_BYTES)),
        )
        .layer(Extension(service))
}
