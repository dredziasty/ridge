use super::{
    mapper::{
        build_route_geojson, derive_trip_date, extract_track_timestamps, normalize_tags,
        parse_trip_date, require_access, resolve_elevation_profile, row_to_saved_route,
        row_to_summary, validate_track_timestamps,
    },
    thumbnail::{build_route_thumbnail_path, simplify_polyline_rdp},
};
use crate::{
    auth::CurrentUser,
    dem::DemService,
    realtime::{
        EVENT_ADMIN_USERS_CHANGED, EVENT_DB_STATS_CHANGED, EventAudience, RealtimeHub,
        RouteChangeKind, RouteChangedEvent,
    },
    routes::{
        dto::{
            CopyRoutePayload, CreateRoutePayload, RouteGeometrySummary, RouteSummary, SavedRoute,
        },
        error::RouteError,
        model::{RouteAccess, RouteTrackMatchData},
        repo::{self, InsertRouteParams},
    },
};
use sqlx::PgPool;
use std::collections::HashMap;
use uuid::Uuid;

pub async fn list_routes(db: &PgPool, user_id: Uuid) -> Result<Vec<RouteSummary>, RouteError> {
    let mut rows = repo::find_all_for_user(db, user_id).await?;

    if rows.iter().any(|r| r.thumbnail_path.is_none()) {
        let missing = repo::find_missing_thumbnails_for_user(db, user_id).await?;
        let mut computed = HashMap::with_capacity(missing.len());
        for entry in missing {
            let coords: Vec<[f32; 2]> = entry
                .geojson
                .0
                .pointer("/geometry/coordinates")
                .and_then(|v| serde_json::from_value(v.clone()).ok())
                .unwrap_or_default();
            if let Some(path) = build_route_thumbnail_path(&coords) {
                let _ = repo::set_thumbnail_path(db, entry.id, &path).await;
                computed.insert(entry.id, path);
            }
        }
        for row in &mut rows {
            if row.thumbnail_path.is_none() {
                row.thumbnail_path = computed.remove(&row.id);
            }
        }
    }

    Ok(rows.into_iter().map(row_to_summary).collect())
}

pub async fn list_route_geometries(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<RouteGeometrySummary>, RouteError> {
    let rows = repo::find_all_geometries_for_user(db, user_id).await?;
    Ok(rows
        .into_iter()
        .filter_map(|row| {
            let coords: Vec<[f32; 2]> = row
                .geojson
                .0
                .pointer("/geometry/coordinates")
                .and_then(|v| serde_json::from_value(v.clone()).ok())
                .unwrap_or_default();
            if coords.len() < 2 {
                return None;
            }
            let simplified = simplify_polyline_rdp(&coords, 0.00018, 260);
            Some(RouteGeometrySummary {
                id: row.id.to_string(),
                name: row.name,
                distance_km: (row.distance_m / 1000.0) as f32,
                ascent_m: row.ascent_m,
                tags: row.tags,
                planned_for_print: row.planned_for_print,
                print_count: row.print_count,
                coords: simplified,
                access_role: row.access_role,
            })
        })
        .collect())
}

pub async fn get_route(db: &PgPool, id: Uuid, user_id: Uuid) -> Result<SavedRoute, RouteError> {
    let row = repo::find_by_id_for_user(db, id, user_id)
        .await?
        .ok_or(RouteError::NotFound("route_not_found"))?;

    Ok(row_to_saved_route(row))
}

pub async fn check_access(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<RouteAccess, RouteError> {
    require_access(db, route_id, user_id).await
}

pub async fn list_accessible_route_ids(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<Uuid>, RouteError> {
    Ok(repo::find_accessible_route_ids(db, user_id).await?)
}

pub async fn list_route_member_ids(db: &PgPool, route_id: Uuid) -> Result<Vec<Uuid>, RouteError> {
    Ok(repo::find_route_member_ids(db, route_id).await?)
}

pub async fn get_track_for_matching(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<RouteTrackMatchData, RouteError> {
    let row = repo::find_by_id_for_user(db, route_id, user_id)
        .await?
        .ok_or(RouteError::NotFound("route_not_found"))?;

    let coords: Vec<[f32; 2]> = row
        .geojson
        .0
        .pointer("/geometry/coordinates")
        .and_then(|value| serde_json::from_value(value.clone()).ok())
        .unwrap_or_default();
    let timestamps = extract_track_timestamps(&row.geojson.0, coords.len());
    let access = RouteAccess::from_db(&row.access_role);

    Ok(RouteTrackMatchData {
        coords,
        timestamps,
        access,
    })
}

pub async fn create_route(
    db: &PgPool,
    dem: &DemService,
    realtime: &RealtimeHub,
    user: &CurrentUser,
    payload: CreateRoutePayload,
    origin_client_id: Option<&str>,
) -> Result<RouteSummary, RouteError> {
    if payload.route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }
    if !payload.distance_km.is_finite() || payload.distance_km < 0.0 {
        return Err(RouteError::InvalidInput("Invalid distance".into()));
    }

    let name = if payload.name.trim().is_empty() {
        format!("Route {:.1} km", payload.distance_km)
    } else {
        payload.name.trim().to_string()
    };

    let tags = normalize_tags(&payload.tags);
    let track_timestamps =
        validate_track_timestamps(payload.track_timestamps, payload.route_coords.len())?;
    let trip_date = match payload
        .trip_date
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        Some(raw) => Some(parse_trip_date(raw)?),
        None => derive_trip_date(track_timestamps.as_deref()),
    };

    let (elevation_profile, ascent_m, descent_m) =
        resolve_elevation_profile(dem, &payload.route_coords, payload.elevation_profile).await?;

    let geojson = build_route_geojson(
        &payload.route_coords,
        &payload.waypoints,
        payload.source.as_deref(),
        track_timestamps.as_deref(),
    );
    let thumbnail_path = build_route_thumbnail_path(&payload.route_coords);

    let inserted = repo::insert(
        db,
        InsertRouteParams {
            user_id: user.id,
            name: &name,
            distance_m: f64::from(payload.distance_km) * 1000.0,
            ascent_m,
            descent_m,
            elevation_profile: elevation_profile.as_deref(),
            geojson,
            tags: &tags,
            planned_for_print: payload.planned_for_print,
            thumbnail_path: thumbnail_path.as_deref(),
            trip_date,
        },
    )
    .await?;

    let owner_display_name = if user.display_name.trim().is_empty() {
        user.username.clone()
    } else {
        user.display_name.clone()
    };

    realtime.publish_excluding(
        EventAudience::Users(vec![user.id]),
        origin_client_id,
        &RouteChangedEvent::new(inserted.id, RouteChangeKind::Created, user.id),
    );
    realtime.notify_admins(EVENT_ADMIN_USERS_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);

    Ok(RouteSummary {
        id: inserted.id.to_string(),
        name,
        distance_km: payload.distance_km,
        created_at: inserted.created_at.to_rfc3339(),
        ascent_m,
        tags,
        planned_for_print: payload.planned_for_print,
        exclude_from_stats: false,
        print_count: 0,
        thumbnail_path,
        trip_date: trip_date.map(|d| d.format("%Y-%m-%d").to_string()),
        access_role: "owner".into(),
        owner_username: user.username.clone(),
        owner_display_name,
        shared_with_count: 0,
    })
}

pub async fn copy_route(
    db: &PgPool,
    realtime: &RealtimeHub,
    id: Uuid,
    user: &CurrentUser,
    payload: CopyRoutePayload,
    origin_client_id: Option<&str>,
) -> Result<RouteSummary, RouteError> {
    let source = repo::find_by_id_for_user(db, id, user.id)
        .await?
        .ok_or(RouteError::NotFound("route_not_found"))?;

    let name = payload
        .name
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string)
        .unwrap_or_else(|| {
            if source.access_role == "owner" {
                format!("{} (kopia)", source.name)
            } else {
                source.name.clone()
            }
        });

    let elevation_profile = source.elevation_profile.as_ref().map(|j| j.0.as_slice());
    let studio_config = source.studio_config.as_ref().map(|j| &j.0);

    let inserted = repo::insert(
        db,
        InsertRouteParams {
            user_id: user.id,
            name: &name,
            distance_m: source.distance_m,
            ascent_m: source.ascent_m,
            descent_m: source.descent_m,
            elevation_profile,
            geojson: source.geojson.0,
            tags: &source.tags,
            planned_for_print: false,
            thumbnail_path: source.thumbnail_path.as_deref(),
            trip_date: source.trip_date,
        },
    )
    .await?;

    if let Some(cfg) = studio_config {
        repo::upsert_studio_config(db, inserted.id, user.id, cfg).await?;
    }

    let owner_display_name = if user.display_name.trim().is_empty() {
        user.username.clone()
    } else {
        user.display_name.clone()
    };

    realtime.publish_excluding(
        EventAudience::Users(vec![user.id]),
        origin_client_id,
        &RouteChangedEvent::new(inserted.id, RouteChangeKind::Created, user.id),
    );
    realtime.notify_admins(EVENT_ADMIN_USERS_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);

    Ok(RouteSummary {
        id: inserted.id.to_string(),
        name,
        distance_km: (source.distance_m / 1000.0) as f32,
        created_at: inserted.created_at.to_rfc3339(),
        ascent_m: source.ascent_m,
        tags: source.tags,
        planned_for_print: false,
        exclude_from_stats: false,
        print_count: 0,
        thumbnail_path: source.thumbnail_path,
        trip_date: source.trip_date.map(|d| d.format("%Y-%m-%d").to_string()),
        access_role: "owner".into(),
        owner_username: user.username.clone(),
        owner_display_name,
        shared_with_count: 0,
    })
}
