use super::{
    crud::get_route,
    mapper::{
        build_route_geojson, normalize_tags, parse_trip_date, require_access, require_edit_access,
        resolve_elevation_profile, row_to_saved_route, row_to_summary, validate_track_timestamps,
    },
    notify_route_members_changed,
    thumbnail::build_route_thumbnail_path,
};
use crate::{
    dem::{DemService, DemSourceUsed, elevation},
    realtime::{
        EVENT_ADMIN_USERS_CHANGED, EVENT_DB_STATS_CHANGED, EVENT_PHOTO_STORAGE_CHANGED,
        EventAudience, RealtimeHub, RouteChangeKind, RouteRemovedEvent, RouteRemovedReason,
    },
    routes::{
        dto::{RouteSummary, SavedRoute, UpdateRouteGeometryPayload, UpdateRoutePayload},
        error::RouteError,
        repo::{self, UpdateGeometryParams, UpdateMetaParams},
    },
    storage::{PhotoStorage, route_prefix},
};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn update_route_geometry(
    db: &PgPool,
    dem: &DemService,
    realtime: &RealtimeHub,
    id: Uuid,
    user_id: Uuid,
    payload: UpdateRouteGeometryPayload,
    origin_client_id: Option<&str>,
) -> Result<SavedRoute, RouteError> {
    if payload.route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }
    if !payload.distance_km.is_finite() || payload.distance_km < 0.0 {
        return Err(RouteError::InvalidInput("Invalid distance".into()));
    }

    require_edit_access(db, id, user_id).await?;

    let existing = repo::find_by_id_for_user(db, id, user_id)
        .await?
        .ok_or(RouteError::NotFound("route_not_found"))?;

    let existing_source = existing
        .geojson
        .0
        .pointer("/properties/source")
        .and_then(|v| v.as_str())
        .map(str::to_string);

    let track_timestamps =
        validate_track_timestamps(payload.track_timestamps, payload.route_coords.len())?;

    let (elevation_profile, ascent_m, descent_m) =
        resolve_elevation_profile(dem, &payload.route_coords, payload.elevation_profile).await?;

    let effective_source = payload.source.as_deref().or(existing_source.as_deref());
    let geojson = build_route_geojson(
        &payload.route_coords,
        &payload.waypoints,
        effective_source,
        track_timestamps.as_deref(),
    );
    let thumbnail_path = build_route_thumbnail_path(&payload.route_coords);

    let updated = repo::update_geometry(
        db,
        UpdateGeometryParams {
            id,
            user_id,
            distance_m: f64::from(payload.distance_km) * 1000.0,
            ascent_m,
            descent_m,
            elevation_profile: elevation_profile.as_deref(),
            geojson,
            thumbnail_path: thumbnail_path.as_deref(),
        },
    )
    .await?
    .ok_or(RouteError::NotFound("route_not_found"))?;

    let saved = row_to_saved_route(updated);
    notify_route_members_changed(
        db,
        realtime,
        id,
        RouteChangeKind::Geometry,
        user_id,
        origin_client_id,
    )
    .await;
    Ok(saved)
}

pub async fn refresh_route_elevation(
    db: &PgPool,
    dem: &DemService,
    realtime: &RealtimeHub,
    id: Uuid,
    user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(SavedRoute, DemSourceUsed), RouteError> {
    require_edit_access(db, id, user_id).await?;

    let existing = get_route(db, id, user_id).await?;
    if existing.route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }

    let result = elevation::profile_for(dem, &existing.route_coords)
        .await
        .ok_or(RouteError::NotFound("elevation_unavailable"))?;

    let ascent_m = Some(elevation::ascent_m(&result.profile)).filter(|v| v.is_finite());
    let descent_m = elevation::descent_m(&result.profile);
    let descent_m = if descent_m.is_finite() {
        descent_m
    } else {
        0.0
    };

    let updated = repo::update_elevation(
        db,
        id,
        user_id,
        ascent_m,
        descent_m,
        Some(&result.profile),
    )
    .await?
    .ok_or(RouteError::NotFound("route_not_found"))?;

    tracing::info!(
        route_id = %id,
        dem_source = result.source.as_label(),
        ?ascent_m,
        points = result.profile.len(),
        "Refreshed route elevation profile"
    );

    let saved = row_to_saved_route(updated);
    notify_route_members_changed(
        db,
        realtime,
        id,
        RouteChangeKind::Elevation,
        user_id,
        origin_client_id,
    )
    .await;
    Ok((saved, result.source))
}

pub async fn delete_route(
    db: &PgPool,
    photo_storage: &dyn PhotoStorage,
    realtime: &RealtimeHub,
    id: Uuid,
    user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), RouteError> {
    let access = require_access(db, id, user_id).await?;
    if !access.can_delete() {
        return Err(RouteError::Forbidden("route_delete_owner_required"));
    }
    let members = repo::find_route_member_ids(db, id)
        .await
        .unwrap_or_else(|_| vec![user_id]);
    if !repo::delete_owned(db, id, user_id).await? {
        return Err(RouteError::NotFound("route_not_found"));
    }
    if let Err(err) = photo_storage.delete_prefix(&route_prefix(id)).await {
        tracing::warn!(error = %err, route_id = %id, "Failed to clean up route photos directory");
    }
    if !members.is_empty() {
        realtime.publish_excluding(
            EventAudience::Users(members),
            origin_client_id,
            &RouteRemovedEvent::new(id, RouteRemovedReason::Deleted, user_id),
        );
    }
    realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
    realtime.notify_admins(EVENT_ADMIN_USERS_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(())
}

pub async fn update_route_meta(
    db: &PgPool,
    realtime: &RealtimeHub,
    id: Uuid,
    user_id: Uuid,
    payload: UpdateRoutePayload,
    origin_client_id: Option<&str>,
) -> Result<RouteSummary, RouteError> {
    require_edit_access(db, id, user_id).await?;

    let name = match payload.name {
        Some(raw) => {
            let trimmed = raw.trim().to_string();
            if trimmed.is_empty() {
                return Err(RouteError::InvalidInput("Route name cannot be empty".into()));
            }
            Some(trimmed)
        }
        None => None,
    };

    let tags = payload.tags.as_deref().map(normalize_tags);
    let (update_trip_date, trip_date) = match payload.trip_date {
        None => (false, None),
        Some(None) => (true, None),
        Some(Some(raw)) => (true, Some(parse_trip_date(&raw)?)),
    };

    let row = repo::update_meta(
        db,
        UpdateMetaParams {
            id,
            user_id,
            name: name.as_deref(),
            tags: tags.as_deref(),
            planned_for_print: payload.planned_for_print,
            update_trip_date,
            trip_date,
        },
    )
    .await?
    .ok_or(RouteError::NotFound("route_not_found"))?;

    let summary = row_to_summary(row);
    notify_route_members_changed(
        db,
        realtime,
        id,
        RouteChangeKind::Meta,
        user_id,
        origin_client_id,
    )
    .await;
    Ok(summary)
}

pub async fn claim_orphan_routes(
    db: &PgPool,
    user_id: Uuid,
    username: &str,
) -> Result<u64, sqlx::Error> {
    let claimed = repo::claim_orphan_routes(db, user_id).await?;
    if claimed > 0 {
        tracing::info!(
            admin_id = %user_id,
            username = %username,
            routes_claimed = claimed,
            "Claimed pre-auth routes for admin account"
        );
    }
    Ok(claimed)
}
