use super::{
    config::PhotoConfig,
    dto::{
        MatchRoutePhotosPayload, MatchRoutePhotosResultDto, RoutePhotoCountDto, RoutePhotoDto,
        UpdateRoutePhotoPayload,
    },
    error::PhotoError,
    service::{self, DeletePhotoDeps, UploadPhotoDeps, UploadPhotoInput},
};
use crate::{
    auth::AuthUser,
    error::ApiError,
    jobs::JobQueue,
    realtime::{ClientId, RealtimeHub},
    storage::PhotoStorage,
};
use axum::{
    Extension, Json,
    extract::{Multipart, Path, State},
    http::StatusCode,
};
use bytes::Bytes;
use chrono::DateTime;
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

impl From<PhotoError> for ApiError {
    fn from(err: PhotoError) -> Self {
        match err {
            PhotoError::Route(route_err) => ApiError::from(route_err),
            PhotoError::NotFound => Self::not_found("photo_not_found", "Zdjęcie nie istnieje"),
            PhotoError::OriginalNotFound => Self::not_found(
                "photo_original_not_found",
                "Oryginalny plik zdjęcia nie jest dostępny",
            ),
            PhotoError::StillProcessing => Self::new(
                StatusCode::CONFLICT,
                "photo_still_processing",
                "Zdjęcie jest jeszcze przetwarzane",
            ),
            PhotoError::InvalidInput(msg) => Self::bad_request("invalid_photo_input", msg),
            PhotoError::UnsupportedFormat(msg) => {
                Self::new(StatusCode::UNSUPPORTED_MEDIA_TYPE, "unsupported_format", msg)
            }
            PhotoError::PayloadTooLarge(mb) => Self::new(
                StatusCode::PAYLOAD_TOO_LARGE,
                "photo_too_large",
                format!("Plik przekracza limit {mb} MB"),
            ),
            PhotoError::Processing(msg) => {
                tracing::warn!(error = %msg, "Photo processing error");
                Self::bad_request("photo_processing_failed", "Nie udało się przetworzyć zdjęcia")
            }
            PhotoError::BlobStorage(err) => {
                tracing::error!(error = %err, "Photo blob storage error");
                Self::internal()
            }
            PhotoError::JobQueue(err) => {
                tracing::error!(error = %err, "Photo background job queue error");
                Self::internal()
            }
            PhotoError::Database(sql_err) => Self::from_db(sql_err, "photos"),
        }
    }
}

pub async fn list_photo_counts(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<RoutePhotoCountDto>>, ApiError> {
    let counts = service::list_photo_counts(&db, user.id).await?;
    Ok(Json(counts))
}

pub async fn list_route_photos(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(route_id): Path<Uuid>,
) -> Result<Json<Vec<RoutePhotoDto>>, ApiError> {
    let photos = service::list_route_photos(&db, route_id, user.id).await?;
    Ok(Json(photos))
}

pub async fn upload_route_photo(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    State(job_queue): State<Arc<JobQueue>>,
    State(realtime): State<Arc<RealtimeHub>>,
    Extension(photo_config): Extension<Arc<PhotoConfig>>,
    user: AuthUser,
    client_id: ClientId,
    Path(route_id): Path<Uuid>,
    mut multipart: Multipart,
) -> Result<(StatusCode, Json<RoutePhotoDto>), ApiError> {
    let mut raw_bytes: Option<Bytes> = None;
    let mut original_filename = String::new();
    let mut lon: Option<f64> = None;
    let mut lat: Option<f64> = None;
    let mut taken_at_raw: Option<String> = None;
    let mut tz_offset_minutes: Option<i32> = None;

    while let Some(field) = multipart
        .next_field()
        .await
        .map_err(|err| ApiError::bad_request("invalid_multipart", format!("Błąd uploadu: {err}")))?
    {
        let Some(name) = field.name().map(str::to_string) else {
            continue;
        };
        match name.as_str() {
            "file" => {
                if let Some(fname) = field.file_name() {
                    original_filename = fname.to_string();
                }
                let data = field.bytes().await.map_err(|err| {
                    ApiError::bad_request("invalid_multipart", format!("Błąd odczytu pliku: {err}"))
                })?;
                raw_bytes = Some(data);
            }
            "lon" => {
                if let Ok(text) = field.text().await {
                    lon = text.trim().parse::<f64>().ok();
                }
            }
            "lat" => {
                if let Ok(text) = field.text().await {
                    lat = text.trim().parse::<f64>().ok();
                }
            }
            "taken_at" => {
                if let Ok(text) = field.text().await {
                    taken_at_raw = Some(text);
                }
            }
            "tz_offset_minutes" => {
                if let Ok(text) = field.text().await {
                    tz_offset_minutes = text.trim().parse::<i32>().ok();
                }
            }
            _ => {}
        }
    }

    let raw_bytes = raw_bytes.ok_or_else(|| {
        ApiError::bad_request("missing_file", "Brak pola 'file' w żądaniu multipart")
    })?;

    let taken_at = match taken_at_raw
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        Some(raw) => Some(
            DateTime::parse_from_rfc3339(raw)
                .map(|dt| dt.to_utc())
                .map_err(|_| {
                    ApiError::bad_request("invalid_taken_at", "Nieprawidłowa data taken_at")
                })?,
        ),
        None => None,
    };

    let dto = service::upload_photo(
        UploadPhotoDeps {
            db: &db,
            storage: photo_storage.as_ref(),
            job_queue: job_queue.as_ref(),
            realtime: realtime.as_ref(),
            config: photo_config.as_ref(),
            origin_client_id: client_id.as_deref(),
        },
        route_id,
        &user,
        UploadPhotoInput {
            raw_bytes,
            original_filename,
            lon,
            lat,
            taken_at,
            tz_offset_minutes,
        },
    )
    .await?;

    Ok((StatusCode::ACCEPTED, Json(dto)))
}

pub async fn update_route_photo(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path((route_id, photo_id)): Path<(Uuid, Uuid)>,
    Json(payload): Json<UpdateRoutePhotoPayload>,
) -> Result<Json<RoutePhotoDto>, ApiError> {
    let dto = service::update_photo(
        &db,
        realtime.as_ref(),
        route_id,
        photo_id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(dto))
}

pub async fn delete_route_photo(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    State(job_queue): State<Arc<JobQueue>>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path((route_id, photo_id)): Path<(Uuid, Uuid)>,
) -> Result<StatusCode, ApiError> {
    service::delete_photo(
        DeletePhotoDeps {
            db: &db,
            storage: photo_storage.as_ref(),
            job_queue: job_queue.as_ref(),
            realtime: realtime.as_ref(),
            origin_client_id: client_id.as_deref(),
        },
        route_id,
        photo_id,
        user.id,
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn match_route_photos(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(route_id): Path<Uuid>,
    payload: Option<Json<MatchRoutePhotosPayload>>,
) -> Result<Json<MatchRoutePhotosResultDto>, ApiError> {
    let payload = payload.map(|Json(p)| p).unwrap_or_default();
    let result = service::rematch_route_photos(
        &db,
        realtime.as_ref(),
        route_id,
        user.id,
        payload,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(result))
}
