pub mod dto;
pub mod error;
pub mod export_dto;
mod export_handler;
pub mod export_limit;
mod handler;
mod model;
mod repo;
mod service;
pub mod stats_dto;
mod stats_handler;
mod stl;

pub use export_limit::ExportConcurrencyLimiter;
pub use service::{
    check_access, claim_orphan_routes, get_track_for_matching, list_accessible_route_ids,
    list_route_member_ids, sample_ephemeral_terrain,
};
pub use stl::{EphemeralTerrain, EphemeralTerrainParams};

use crate::state::AppState;
use axum::{
    Extension, Router,
    extract::DefaultBodyLimit,
    routing::{delete, get, post, put},
};
use std::sync::Arc;

pub fn router(export_limiter: Arc<ExportConcurrencyLimiter>) -> Router<AppState> {
    Router::new()
        .route("/routes", get(handler::list_routes))
        .route("/routes/geometries", get(handler::list_route_geometries))
        .route("/routes/stats", get(stats_handler::get_route_stats))
        .route(
            "/routes",
            post(handler::create_route).layer(DefaultBodyLimit::max(16 * 1024 * 1024)),
        )
        .route(
            "/routes/{id}",
            get(handler::get_route)
                .put(handler::update_route_geometry)
                .patch(handler::update_route)
                .delete(handler::delete_route)
                .layer(DefaultBodyLimit::max(16 * 1024 * 1024)),
        )
        .route("/routes/{id}/copy", post(handler::copy_route))
        .route(
            "/routes/{id}/elevation/refresh",
            post(handler::refresh_route_elevation),
        )
        .route(
            "/routes/{id}/shares",
            get(handler::list_route_shares).post(handler::upsert_route_share),
        )
        .route("/routes/{id}/shares/me", delete(handler::leave_shared_route))
        .route(
            "/routes/{id}/shares/{target_user_id}",
            delete(handler::delete_route_share),
        )
        .route(
            "/routes/{id}/prints",
            get(handler::list_route_prints).post(handler::create_route_print),
        )
        .route(
            "/routes/{id}/prints/{print_id}",
            delete(handler::delete_route_print),
        )
        .route(
            "/routes/{id}/studio-config",
            put(handler::save_studio_config),
        )
        .route(
            "/routes/{id}/stats-exclusion",
            put(stats_handler::set_route_stats_exclusion),
        )
        .route("/routes/{id}/dem", get(export_handler::export_route_dem))
        .route("/routes/{id}/places", get(export_handler::get_route_places))
        .route("/routes/{id}/3mf", post(export_handler::export_route_3mf))
        .route(
            "/routes/{id}/bundle",
            post(export_handler::export_route_bundle),
        )
        .route(
            "/routes/{id}/inlay/base",
            post(export_handler::export_route_inlay_base),
        )
        .route(
            "/routes/{id}/inlay/insert",
            post(export_handler::export_route_inlay_insert),
        )
        .layer(Extension(export_limiter))
}
