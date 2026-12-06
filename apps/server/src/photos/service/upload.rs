use super::{cleanup_keys, publish_to_route_members, sanitize_filename, validate_coords};
use crate::{
    auth::CurrentUser,
    jobs::JobQueue,
    photos::{
        config::PhotoConfig,
        dto::{PhotoCreatedEventDto, RoutePhotoDto},
        error::PhotoError,
        exif::extract_exif,
        matcher::{DEFAULT_EDGE_SNAP_SECS, DEFAULT_MAX_GAP_SECS, match_timestamp_to_track},
        processor::inspect_header,
        repo::{self, InsertPhotoParams},
        worker::{PHOTO_PROCESS_JOB_KIND, PhotoProcessPayload},
    },
    realtime::{EVENT_DB_STATS_CHANGED, EVENT_PHOTO_STORAGE_CHANGED, RealtimeHub},
    routes::{self, error::RouteError},
    storage::{PhotoStorage, photo_original_key},
};
use bytes::Bytes;
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct UploadPhotoInput {
    pub raw_bytes: Bytes,
    pub original_filename: String,
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub taken_at: Option<DateTime<Utc>>,
    pub tz_offset_minutes: Option<i32>,
}

pub struct UploadPhotoDeps<'a> {
    pub db: &'a PgPool,
    pub storage: &'a dyn PhotoStorage,
    pub job_queue: &'a JobQueue,
    pub realtime: &'a RealtimeHub,
    pub config: &'a PhotoConfig,
    pub origin_client_id: Option<&'a str>,
}

pub async fn upload_photo(
    deps: UploadPhotoDeps<'_>,
    route_id: Uuid,
    user: &CurrentUser,
    input: UploadPhotoInput,
) -> Result<RoutePhotoDto, PhotoError> {
    let UploadPhotoDeps {
        db,
        storage,
        job_queue,
        realtime,
        config,
        origin_client_id,
    } = deps;
    let track = routes::get_track_for_matching(db, route_id, user.id).await?;
    if !track.access.can_edit() {
        return Err(RouteError::Forbidden("route_read_only").into());
    }

    if input.raw_bytes.is_empty() {
        return Err(PhotoError::InvalidInput("Photo file is empty".into()));
    }
    if input.raw_bytes.len() > config.max_upload_bytes {
        return Err(PhotoError::PayloadTooLarge(
            config.max_upload_bytes / (1024 * 1024),
        ));
    }

    let manual_coords = validate_coords(input.lon, input.lat)?;
    let inspected = inspect_header(&input.raw_bytes)?;
    let exif = extract_exif(&input.raw_bytes, input.tz_offset_minutes);
    let taken_at = input.taken_at.or(exif.taken_at);

    let (lon, lat, location_source) = if let Some((lon, lat)) = manual_coords {
        (Some(lon), Some(lat), "manual")
    } else if let (Some(lon), Some(lat)) = (exif.lon, exif.lat) {
        (Some(lon), Some(lat), "exif")
    } else if let (Some(dt), Some(timestamps)) = (taken_at, track.timestamps.as_deref()) {
        match match_timestamp_to_track(
            dt,
            &track.coords,
            timestamps,
            0,
            DEFAULT_MAX_GAP_SECS,
            DEFAULT_EDGE_SNAP_SECS,
        ) {
            Some((lon, lat)) => (Some(lon), Some(lat), "gpx_time"),
            None => (None, None, "none"),
        }
    } else {
        (None, None, "none")
    };

    let photo_id = Uuid::now_v7();
    let orig_key = photo_original_key(route_id, photo_id, inspected.format.ext());
    let original_size_bytes = input.raw_bytes.len() as i64;
    let original_filename = sanitize_filename(&input.original_filename);

    storage.put(&orig_key, input.raw_bytes).await?;

    let inserted = match repo::insert_pending(
        db,
        InsertPhotoParams {
            id: photo_id,
            route_id,
            uploaded_by: user.id,
            original_key: &orig_key,
            original_mime: inspected.format.mime(),
            original_size_bytes,
            original_filename: &original_filename,
            width: inspected.width as i32,
            height: inspected.height as i32,
            taken_at,
            lon,
            lat,
            location_source,
        },
    )
    .await
    {
        Ok(row) => row,
        Err(err) => {
            cleanup_keys(storage, &[orig_key]).await;
            return Err(err.into());
        }
    };

    let job_payload = PhotoProcessPayload { route_id, photo_id };
    match job_queue
        .enqueue_json(
            PHOTO_PROCESS_JOB_KIND,
            &job_payload,
            Some(user.id),
            Some(photo_id.to_string()),
        )
        .await
    {
        Ok(job_id_opt) => {
            if let Some(job_id) = job_id_opt {
                let _ = repo::set_job_id(db, photo_id, job_id).await;
            }
            let dto = RoutePhotoDto::from(inserted);
            publish_to_route_members(
                db,
                realtime,
                route_id,
                origin_client_id,
                &PhotoCreatedEventDto::new(route_id.to_string(), dto.clone()),
            )
            .await;
            realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
            realtime.notify_admins(EVENT_DB_STATS_CHANGED);
            Ok(dto)
        }
        Err(err) => {
            let _ = repo::delete(db, route_id, photo_id).await;
            cleanup_keys(storage, &[orig_key]).await;
            Err(err.into())
        }
    }
}
