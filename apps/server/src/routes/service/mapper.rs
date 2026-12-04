use super::thumbnail::build_route_thumbnail_path;
use crate::{
    dem::{DemService, elevation},
    routes::{
        dto::{ElevationSampleDto, RouteSummary, SavedRoute, StudioConfigDto},
        error::RouteError,
        model::RouteAccess,
        repo,
    },
};
use ridge_core::routes::ElevationSample;
use serde_json::json;
use sqlx::PgPool;
use std::collections::HashSet;
use uuid::Uuid;

pub(super) async fn require_access(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<RouteAccess, RouteError> {
    repo::find_access_role(db, route_id, user_id)
        .await?
        .as_deref()
        .map(RouteAccess::from_db)
        .ok_or(RouteError::NotFound("route_not_found"))
}

pub(super) async fn require_edit_access(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<(), RouteError> {
    let access = require_access(db, route_id, user_id).await?;
    if !access.can_edit() {
        return Err(RouteError::Forbidden("route_read_only"));
    }
    Ok(())
}

pub(super) async fn require_owner_access(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<(), RouteError> {
    let access = require_access(db, route_id, user_id).await?;
    if !access.can_manage_shares() {
        return Err(RouteError::Forbidden("route_owner_required"));
    }
    Ok(())
}

pub(super) fn row_to_summary(row: repo::RouteSummaryRow) -> RouteSummary {
    RouteSummary {
        id: row.id.to_string(),
        name: row.name,
        distance_km: (row.distance_m / 1000.0) as f32,
        created_at: row.created_at.to_rfc3339(),
        ascent_m: row.ascent_m,
        tags: row.tags,
        planned_for_print: row.planned_for_print,
        print_count: row.print_count,
        thumbnail_path: row.thumbnail_path,
        access_role: row.access_role,
        owner_username: row.owner_username,
        owner_display_name: row.owner_display_name,
        shared_with_count: row.shared_with_count,
    }
}

pub(super) fn normalize_tags(raw: &[String]) -> Vec<String> {
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    for tag in raw {
        let trimmed: String = tag.trim().chars().take(32).collect();
        if trimmed.is_empty() {
            continue;
        }
        let key = trimmed.to_lowercase();
        if seen.insert(key) {
            out.push(trimmed);
            if out.len() >= 16 {
                break;
            }
        }
    }
    out
}

pub(super) fn row_to_saved_route(row: repo::RouteRow) -> SavedRoute {
    let route_coords: Vec<[f32; 2]> = row
        .geojson
        .0
        .pointer("/geometry/coordinates")
        .and_then(|value| serde_json::from_value(value.clone()).ok())
        .unwrap_or_default();

    let waypoints = row
        .geojson
        .0
        .pointer("/properties/waypoints")
        .and_then(|value| serde_json::from_value(value.clone()).ok())
        .unwrap_or_default();

    let source = row
        .geojson
        .0
        .pointer("/properties/source")
        .and_then(|value| value.as_str())
        .map(str::to_string);

    let thumbnail_path = row
        .thumbnail_path
        .or_else(|| build_route_thumbnail_path(&route_coords));

    SavedRoute {
        id: row.id.to_string(),
        name: row.name,
        distance_km: (row.distance_m / 1000.0) as f32,
        ascent_m: row.ascent_m,
        elevation_profile: row
            .elevation_profile
            .map(|json| json.0.into_iter().map(ElevationSampleDto::from).collect()),
        studio_config: row
            .studio_config
            .map(|json| StudioConfigDto::from_value(json.0)),
        waypoints,
        route_coords,
        created_at: row.created_at.to_rfc3339(),
        source,
        tags: row.tags,
        planned_for_print: row.planned_for_print,
        print_count: row.print_count,
        thumbnail_path,
        access_role: row.access_role,
        owner_username: row.owner_username,
        owner_display_name: row.owner_display_name,
        shared_with_count: row.shared_with_count,
    }
}

pub(super) async fn resolve_elevation_profile(
    dem: &DemService,
    route_coords: &[[f32; 2]],
    provided: Option<Vec<ElevationSampleDto>>,
) -> Result<(Option<Vec<ElevationSample>>, Option<f64>, f64), RouteError> {
    let elevation_profile = match provided {
        Some(profile_dto) => {
            let profile: Vec<ElevationSample> =
                profile_dto.into_iter().map(ElevationSample::from).collect();
            let valid = profile.first().is_some_and(|point| point.distance_m == 0.0)
                && profile
                    .iter()
                    .all(|point| point.distance_m.is_finite() && point.elevation_m.is_finite())
                && profile
                    .windows(2)
                    .all(|pair| pair[0].distance_m <= pair[1].distance_m);

            if !valid {
                return Err(RouteError::InvalidInput("Invalid elevation profile".into()));
            }
            Some(profile)
        }
        None => elevation::profile_for(dem, route_coords)
            .await
            .map(|res| res.profile),
    };

    let ascent_m = elevation_profile.as_deref().map(elevation::ascent_m);
    if ascent_m.is_some_and(|value| !value.is_finite()) {
        return Err(RouteError::InvalidInput("Invalid ascent".into()));
    }
    let descent_m = elevation_profile
        .as_deref()
        .map(elevation::descent_m)
        .filter(|v| v.is_finite())
        .unwrap_or(0.0);

    Ok((elevation_profile, ascent_m, descent_m))
}

pub(super) fn build_route_geojson(
    route_coords: &[[f32; 2]],
    waypoints: &[[f32; 2]],
    source: Option<&str>,
) -> serde_json::Value {
    let mut properties = serde_json::Map::new();
    properties.insert("waypoints".into(), json!(waypoints));
    if let Some(src) = source.filter(|s| matches!(*s, "gpx" | "routed")) {
        properties.insert("source".into(), json!(src));
    }

    json!({
        "type": "Feature",
        "geometry": {
            "type": "LineString",
            "coordinates": route_coords,
        },
        "properties": properties
    })
}
