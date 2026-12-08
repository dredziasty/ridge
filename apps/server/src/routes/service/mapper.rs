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
use chrono::{DateTime, NaiveDate};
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
        exclude_from_stats: row.exclude_from_stats,
        print_count: row.print_count,
        thumbnail_path: row.thumbnail_path,
        trip_date: row.trip_date.map(|d| d.format("%Y-%m-%d").to_string()),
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

    let track_timestamps = extract_track_timestamps(&row.geojson.0, route_coords.len());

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
        track_timestamps,
        tags: row.tags,
        planned_for_print: row.planned_for_print,
        exclude_from_stats: row.exclude_from_stats,
        print_count: row.print_count,
        thumbnail_path,
        trip_date: row.trip_date.map(|d| d.format("%Y-%m-%d").to_string()),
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

pub(super) fn parse_trip_date(raw: &str) -> Result<NaiveDate, RouteError> {
    NaiveDate::parse_from_str(raw.trim(), "%Y-%m-%d")
        .map_err(|_| RouteError::InvalidInput("Invalid trip_date format (expected YYYY-MM-DD)".into()))
}

pub(super) fn derive_trip_date(timestamps: Option<&[Option<i64>]>) -> Option<NaiveDate> {
    let first_ts = timestamps?.iter().flatten().copied().next()?;
    DateTime::from_timestamp(first_ts, 0).map(|dt| dt.date_naive())
}

pub(super) fn validate_track_timestamps(
    raw: Option<Vec<Option<i64>>>,
    coords_len: usize,
) -> Result<Option<Vec<Option<i64>>>, RouteError> {
    let Some(ts) = raw else {
        return Ok(None);
    };
    if ts.len() != coords_len {
        return Err(RouteError::InvalidInput(
            "track_timestamps length must match route_coords length".into(),
        ));
    }
    if !ts.iter().any(Option::is_some) {
        return Ok(None);
    }
    Ok(Some(ts))
}

pub(super) fn extract_track_timestamps(
    geojson: &serde_json::Value,
    coords_len: usize,
) -> Option<Vec<Option<i64>>> {
    let ts: Vec<Option<i64>> = geojson
        .pointer("/properties/timestamps")
        .and_then(|value| serde_json::from_value(value.clone()).ok())?;
    if ts.len() == coords_len && ts.iter().any(Option::is_some) {
        Some(ts)
    } else {
        None
    }
}

pub(super) fn build_route_geojson(
    route_coords: &[[f32; 2]],
    waypoints: &[[f32; 2]],
    source: Option<&str>,
    track_timestamps: Option<&[Option<i64>]>,
) -> serde_json::Value {
    let mut properties = serde_json::Map::new();
    properties.insert("waypoints".into(), json!(waypoints));
    if let Some(src) = source.filter(|s| matches!(*s, "gpx" | "routed")) {
        properties.insert("source".into(), json!(src));
    }
    if let Some(ts) = track_timestamps
        && ts.len() == route_coords.len()
        && ts.iter().any(Option::is_some)
    {
        properties.insert("timestamps".into(), json!(ts));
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
