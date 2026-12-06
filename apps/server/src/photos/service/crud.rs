use super::{cleanup_keys, publish_to_route_members, sanitize_filename, validate_coords};
use crate::{
    jobs::JobQueue,
    photos::{
        dto::{
            MatchRoutePhotosPayload, MatchRoutePhotosResultDto, PhotoUpdatedEventDto,
            RoutePhotoCountDto, RoutePhotoDto, UpdateRoutePhotoPayload,
        },
        error::PhotoError,
        matcher::{DEFAULT_EDGE_SNAP_SECS, DEFAULT_MAX_GAP_SECS, match_timestamp_to_track},
        repo::{self, UpdatePhotoParams},
        worker::PHOTO_PROCESS_JOB_KIND,
    },
    realtime::{
        EVENT_DB_STATS_CHANGED, EVENT_PHOTO_STORAGE_CHANGED, PhotoDeletedEvent, PhotosMatchedEvent,
        RealtimeHub,
    },
    routes::{self, error::RouteError},
    storage::{PhotoStorage, StorageError},
};
use bytes::Bytes;
use chrono::DateTime;
use sqlx::PgPool;
use uuid::Uuid;

const MAX_TIME_OFFSET_SECS: i64 = 14 * 3600;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PhotoVariant {
    Full,
    Thumb,
    Original,
}

pub struct PhotoBlob {
    pub data: Bytes,
    pub mime: String,
    pub etag: String,
    pub download_filename: Option<String>,
}

pub async fn list_photo_counts(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<RoutePhotoCountDto>, PhotoError> {
    let route_ids = routes::list_accessible_route_ids(db, user_id).await?;
    let rows = repo::count_by_route_ids(db, &route_ids).await?;
    Ok(rows.into_iter().map(RoutePhotoCountDto::from).collect())
}

pub async fn list_route_photos(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<Vec<RoutePhotoDto>, PhotoError> {
    routes::check_access(db, route_id, user_id).await?;
    let rows = repo::list_by_route(db, route_id).await?;
    Ok(rows.into_iter().map(RoutePhotoDto::from).collect())
}

pub struct DeletePhotoDeps<'a> {
    pub db: &'a PgPool,
    pub storage: &'a dyn PhotoStorage,
    pub job_queue: &'a JobQueue,
    pub realtime: &'a RealtimeHub,
    pub origin_client_id: Option<&'a str>,
}

pub async fn update_photo(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    photo_id: Uuid,
    user_id: Uuid,
    payload: UpdateRoutePhotoPayload,
    origin_client_id: Option<&str>,
) -> Result<RoutePhotoDto, PhotoError> {
    let access = routes::check_access(db, route_id, user_id).await?;
    if !access.can_edit() {
        return Err(RouteError::Forbidden("route_read_only").into());
    }

    let (update_location, lon, lat, location_source) = if payload.clear_location {
        (true, None, None, Some("none"))
    } else if let Some((lon, lat)) = validate_coords(payload.lon, payload.lat)? {
        (true, Some(lon), Some(lat), Some("manual"))
    } else {
        (false, None, None, None)
    };

    let (update_taken_at, taken_at) = match payload.taken_at {
        None => (false, None),
        Some(None) => (true, None),
        Some(Some(raw)) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                (true, None)
            } else {
                let parsed = DateTime::parse_from_rfc3339(trimmed)
                    .map(|dt| dt.to_utc())
                    .map_err(|_| PhotoError::InvalidInput("Invalid taken_at timestamp".into()))?;
                (true, Some(parsed))
            }
        }
    };

    let updated = repo::update(
        db,
        UpdatePhotoParams {
            id: photo_id,
            route_id,
            update_location,
            lon,
            lat,
            location_source,
            update_taken_at,
            taken_at,
        },
    )
    .await?
    .ok_or(PhotoError::NotFound)?;

    let dto = RoutePhotoDto::from(updated);
    publish_to_route_members(
        db,
        realtime,
        route_id,
        origin_client_id,
        &PhotoUpdatedEventDto::new(route_id.to_string(), dto.clone()),
    )
    .await;
    Ok(dto)
}

pub async fn delete_photo(
    deps: DeletePhotoDeps<'_>,
    route_id: Uuid,
    photo_id: Uuid,
    user_id: Uuid,
) -> Result<(), PhotoError> {
    let DeletePhotoDeps {
        db,
        storage,
        job_queue,
        realtime,
        origin_client_id,
    } = deps;
    let access = routes::check_access(db, route_id, user_id).await?;
    if !access.can_edit() {
        return Err(RouteError::Forbidden("route_read_only").into());
    }

    let _ = job_queue
        .cancel_by_dedupe_key(PHOTO_PROCESS_JOB_KIND, &photo_id.to_string())
        .await;

    let deleted = repo::delete(db, route_id, photo_id)
        .await?
        .ok_or(PhotoError::NotFound)?;

    let mut keys = vec![deleted.storage_key, deleted.thumb_key];
    if let Some(orig) = deleted.original_key {
        keys.push(orig);
    }
    cleanup_keys(storage, &keys).await;
    publish_to_route_members(
        db,
        realtime,
        route_id,
        origin_client_id,
        &PhotoDeletedEvent::new(route_id, photo_id),
    )
    .await;
    realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
    realtime.notify_admins(EVENT_DB_STATS_CHANGED);
    Ok(())
}

pub async fn rematch_route_photos(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    user_id: Uuid,
    payload: MatchRoutePhotosPayload,
    origin_client_id: Option<&str>,
) -> Result<MatchRoutePhotosResultDto, PhotoError> {
    let track = routes::get_track_for_matching(db, route_id, user_id).await?;
    if !track.access.can_edit() {
        return Err(RouteError::Forbidden("route_read_only").into());
    }

    let Some(timestamps) = track.timestamps.as_deref() else {
        return Err(PhotoError::InvalidInput(
            "This route has no GPX timestamps for automatic matching".into(),
        ));
    };

    let offset = payload
        .time_offset_secs
        .unwrap_or(0)
        .clamp(-MAX_TIME_OFFSET_SECS, MAX_TIME_OFFSET_SECS);
    let existing = repo::list_by_route(db, route_id).await?;
    let mut matched_count = 0usize;

    for photo in &existing {
        let eligible = photo.location_source == "none"
            || (payload.overwrite_gpx_matches && photo.location_source == "gpx_time");
        let Some(taken_at) = photo.taken_at else {
            continue;
        };
        if !eligible {
            continue;
        }
        if let Some((lon, lat)) = match_timestamp_to_track(
            taken_at,
            &track.coords,
            timestamps,
            offset,
            DEFAULT_MAX_GAP_SECS,
            DEFAULT_EDGE_SNAP_SECS,
        ) && repo::update_matched_location(db, route_id, photo.id, lon, lat).await?
        {
            matched_count += 1;
        }
    }

    let refreshed = repo::list_by_route(db, route_id).await?;
    if matched_count > 0 {
        publish_to_route_members(
            db,
            realtime,
            route_id,
            origin_client_id,
            &PhotosMatchedEvent::new(route_id, matched_count),
        )
        .await;
    }
    Ok(MatchRoutePhotosResultDto {
        matched_count,
        photos: refreshed.into_iter().map(RoutePhotoDto::from).collect(),
    })
}

pub async fn get_photo_blob(
    db: &PgPool,
    storage: &dyn PhotoStorage,
    route_id: Uuid,
    photo_id: Uuid,
    user_id: Uuid,
    variant: PhotoVariant,
) -> Result<PhotoBlob, PhotoError> {
    routes::check_access(db, route_id, user_id).await?;
    let row = repo::find_blob_by_id(db, route_id, photo_id)
        .await?
        .ok_or(PhotoError::NotFound)?;

    let (key, mime, etag, download_filename) = match variant {
        PhotoVariant::Full => {
            if row.status != "ready" || row.storage_key.is_empty() {
                return Err(PhotoError::StillProcessing);
            }
            (
                row.storage_key,
                "image/webp".to_string(),
                format!("\"{}\"", row.id),
                None,
            )
        }
        PhotoVariant::Thumb => {
            if row.status != "ready" || row.thumb_key.is_empty() {
                return Err(PhotoError::StillProcessing);
            }
            (
                row.thumb_key,
                "image/webp".to_string(),
                format!("\"{}-thumb\"", row.id),
                None,
            )
        }
        PhotoVariant::Original => {
            let key = row.original_key.ok_or(PhotoError::OriginalNotFound)?;
            let fallback_ext = mime_to_ext(&row.original_mime);
            let filename = build_download_filename(&row.original_filename, row.id, fallback_ext);
            (
                key,
                row.original_mime,
                format!("\"{}-orig\"", row.id),
                Some(filename),
            )
        }
    };

    let data = storage.get(&key).await.map_err(|err| match err {
        StorageError::NotFound => PhotoError::NotFound,
        other => PhotoError::BlobStorage(other),
    })?;

    Ok(PhotoBlob {
        data,
        mime,
        etag,
        download_filename,
    })
}

fn mime_to_ext(mime: &str) -> &'static str {
    match mime {
        "image/png" => "png",
        "image/webp" => "webp",
        _ => "jpg",
    }
}

fn build_download_filename(original: &str, photo_id: Uuid, ext: &str) -> String {
    let cleaned = sanitize_filename(original);
    if cleaned.is_empty() {
        return format!("ridge-{photo_id}.{ext}");
    }
    if cleaned.contains('.') {
        cleaned
    } else {
        format!("{cleaned}.{ext}")
    }
}
