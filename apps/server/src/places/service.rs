use super::{
    dto::{
        AlongRoutePayload, AlongRoutePlacesResponse, PlaceDto, PlaceSearchResponse,
        RecordRecentPlacePayload, SearchQuery,
    },
    error::PlaceError,
    geometry::{METERS_PER_DEG_LAT, match_and_deduplicate_places},
    normalize::normalize_query,
    repo::{self, UpsertRecentPlaceParams},
};
use crate::realtime::{EVENT_RECENT_PLACES_CHANGED, RealtimeHub};
use sqlx::PgPool;
use uuid::Uuid;

pub use super::geometry::point_to_polyline_dist_m;

const MAX_RECENT_PLACES: i64 = 8;

#[derive(Debug, Clone)]
pub struct BboxPlaceCandidate {
    pub id: Uuid,
    pub name: String,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
    pub importance: i16,
}

pub(super) fn sanitize_recent_place(
    payload: RecordRecentPlacePayload,
) -> Result<RecordRecentPlacePayload, PlaceError> {
    let id: String = payload.id.trim().chars().take(128).collect();
    let name: String = payload.name.trim().chars().take(200).collect();
    let kind: String = payload.kind.trim().chars().take(48).collect();
    let alt_name = payload
        .alt_name
        .map(|s| s.trim().chars().take(200).collect::<String>())
        .filter(|s| !s.is_empty());

    if id.is_empty() || name.is_empty() || kind.is_empty() {
        return Err(PlaceError::InvalidInput(
            "Invalid place identifier or name".into(),
        ));
    }
    if !payload.lon.is_finite()
        || !payload.lat.is_finite()
        || !(-180.0..=180.0).contains(&payload.lon)
        || !(-90.0..=90.0).contains(&payload.lat)
    {
        return Err(PlaceError::InvalidInput("Invalid place coordinates".into()));
    }

    Ok(RecordRecentPlacePayload {
        id,
        name,
        alt_name,
        kind,
        elevation_m: payload.elevation_m,
        lon: payload.lon,
        lat: payload.lat,
    })
}

pub async fn list_recent_places(db: &PgPool, user_id: Uuid) -> Result<Vec<PlaceDto>, PlaceError> {
    let rows = repo::list_recent_places(db, user_id, MAX_RECENT_PLACES).await?;

    Ok(rows
        .into_iter()
        .map(|row| PlaceDto {
            id: row.place_id,
            name: row.name,
            alt_name: row.alt_name,
            kind: row.kind,
            elevation_m: row.elevation_m,
            lon: row.lon,
            lat: row.lat,
        })
        .collect())
}

pub async fn record_recent_place(
    db: &PgPool,
    realtime: &RealtimeHub,
    user_id: Uuid,
    payload: RecordRecentPlacePayload,
    origin_client_id: Option<&str>,
) -> Result<(), PlaceError> {
    let place = sanitize_recent_place(payload)?;
    let params = UpsertRecentPlaceParams {
        user_id,
        place_id: &place.id,
        name: &place.name,
        alt_name: place.alt_name.as_deref(),
        kind: &place.kind,
        elevation_m: place.elevation_m,
        lon: place.lon,
        lat: place.lat,
        max_recent: MAX_RECENT_PLACES,
    };
    repo::upsert_recent_place_and_trim(db, &params).await?;
    realtime.notify_users_excluding(vec![user_id], origin_client_id, EVENT_RECENT_PLACES_CHANGED);
    Ok(())
}

pub async fn delete_recent_place(
    db: &PgPool,
    realtime: &RealtimeHub,
    user_id: Uuid,
    place_id: &str,
    origin_client_id: Option<&str>,
) -> Result<(), PlaceError> {
    let trimmed = place_id.trim();
    if !trimmed.is_empty() {
        repo::delete_recent_place(db, user_id, trimmed).await?;
        realtime.notify_users_excluding(
            vec![user_id],
            origin_client_id,
            EVENT_RECENT_PLACES_CHANGED,
        );
    }
    Ok(())
}

pub async fn clear_recent_places(
    db: &PgPool,
    realtime: &RealtimeHub,
    user_id: Uuid,
    origin_client_id: Option<&str>,
) -> Result<(), PlaceError> {
    repo::clear_recent_places(db, user_id).await?;
    realtime.notify_users_excluding(vec![user_id], origin_client_id, EVENT_RECENT_PLACES_CHANGED);
    Ok(())
}

pub async fn search_places(
    db: &PgPool,
    query: SearchQuery,
) -> Result<PlaceSearchResponse, PlaceError> {
    let normalized = normalize_query(&query.q);
    let limit = query.limit.clamp(1, 20);

    if normalized.len() < 2 {
        return Ok(PlaceSearchResponse {
            items: Vec::new(),
            indexed: true,
        });
    }

    let has_places = repo::has_place_aliases(db).await?;
    if !has_places {
        return Ok(PlaceSearchResponse {
            items: Vec::new(),
            indexed: false,
        });
    }

    let prefix_pattern = format!("{normalized}%");
    let contains_pattern = format!("%{normalized}%");
    let word_start_pattern = format!("% {normalized}%");

    let rows = repo::search_places(
        db,
        &normalized,
        &prefix_pattern,
        &contains_pattern,
        &word_start_pattern,
        limit,
    )
    .await?;

    let items = rows
        .into_iter()
        .map(|row| PlaceDto {
            id: row.id.to_string(),
            name: row.name,
            alt_name: row.alt_name,
            kind: row.kind,
            elevation_m: row.elevation_m,
            lon: row.lon,
            lat: row.lat,
        })
        .collect();

    Ok(PlaceSearchResponse {
        items,
        indexed: true,
    })
}

pub async fn places_along_route(
    db: &PgPool,
    payload: AlongRoutePayload,
) -> Result<AlongRoutePlacesResponse, PlaceError> {
    if payload.coordinates.len() < 2 {
        return Ok(AlongRoutePlacesResponse {
            items: Vec::new(),
            indexed: true,
        });
    }

    let radius_m = if payload.radius_m.is_finite() {
        payload.radius_m.clamp(20.0, 300.0)
    } else {
        100.0
    };
    let limit = payload.limit.clamp(1, 40);

    let has_places = repo::has_places(db).await?;
    if !has_places {
        return Ok(AlongRoutePlacesResponse {
            items: Vec::new(),
            indexed: false,
        });
    }

    let mut min_lon = f64::INFINITY;
    let mut max_lon = f64::NEG_INFINITY;
    let mut min_lat = f64::INFINITY;
    let mut max_lat = f64::NEG_INFINITY;

    for &[lon_f32, lat_f32] in &payload.coordinates {
        let lon = f64::from(lon_f32);
        let lat = f64::from(lat_f32);
        if !(-180.0..=180.0).contains(&lon) || !(-85.0..=85.0).contains(&lat) {
            return Err(PlaceError::InvalidInput(
                "Route coordinates out of range".into(),
            ));
        }
        min_lon = min_lon.min(lon);
        max_lon = max_lon.max(lon);
        min_lat = min_lat.min(lat);
        max_lat = max_lat.max(lat);
    }

    let mid_lat = 0.5 * (min_lat + max_lat);
    let pad_lat = (radius_m + 30.0) / METERS_PER_DEG_LAT;
    let pad_lon = pad_lat / mid_lat.to_radians().cos().abs().max(0.1);

    let rows = repo::find_along_candidates_in_bbox(
        db,
        min_lon - pad_lon,
        max_lon + pad_lon,
        min_lat - pad_lat,
        max_lat + pad_lat,
    )
    .await?;

    let items = match_and_deduplicate_places(&payload.coordinates, rows, radius_m, limit);

    Ok(AlongRoutePlacesResponse {
        items,
        indexed: true,
    })
}

pub async fn has_indexed_places(db: &PgPool) -> Result<bool, PlaceError> {
    Ok(repo::has_places(db).await?)
}

pub async fn find_places_in_bbox(
    db: &PgPool,
    min_lon: f64,
    min_lat: f64,
    max_lon: f64,
    max_lat: f64,
) -> Result<Vec<BboxPlaceCandidate>, PlaceError> {
    let rows = repo::find_route_box_candidates(db, min_lon, max_lon, min_lat, max_lat).await?;

    Ok(rows
        .into_iter()
        .map(|row| BboxPlaceCandidate {
            id: row.id,
            name: row.name,
            kind: row.kind,
            elevation_m: row.elevation_m,
            lon: row.lon,
            lat: row.lat,
            importance: row.importance,
        })
        .collect())
}
