use super::{
    error::PhotoError,
    service::{self, PhotoVariant},
};
use crate::{auth::AuthUser, error::ApiError, storage::PhotoStorage};
use axum::{
    extract::{Path, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::{IntoResponse, Response},
};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

const IMMUTABLE_PRIVATE_CACHE: &str = "private, max-age=31536000, immutable";

pub async fn get_photo_file(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    user: AuthUser,
    headers: HeaderMap,
    Path((route_id, photo_id)): Path<(Uuid, Uuid)>,
) -> Result<Response, ApiError> {
    serve_photo_variant(
        &db,
        photo_storage.as_ref(),
        &user,
        &headers,
        route_id,
        photo_id,
        PhotoVariant::Full,
    )
    .await
}

pub async fn get_photo_thumb(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    user: AuthUser,
    headers: HeaderMap,
    Path((route_id, photo_id)): Path<(Uuid, Uuid)>,
) -> Result<Response, ApiError> {
    serve_photo_variant(
        &db,
        photo_storage.as_ref(),
        &user,
        &headers,
        route_id,
        photo_id,
        PhotoVariant::Thumb,
    )
    .await
}

pub async fn get_photo_original(
    State(db): State<PgPool>,
    State(photo_storage): State<Arc<dyn PhotoStorage>>,
    user: AuthUser,
    headers: HeaderMap,
    Path((route_id, photo_id)): Path<(Uuid, Uuid)>,
) -> Result<Response, ApiError> {
    serve_photo_variant(
        &db,
        photo_storage.as_ref(),
        &user,
        &headers,
        route_id,
        photo_id,
        PhotoVariant::Original,
    )
    .await
}

async fn serve_photo_variant(
    db: &PgPool,
    storage: &dyn PhotoStorage,
    user: &AuthUser,
    req_headers: &HeaderMap,
    route_id: Uuid,
    photo_id: Uuid,
    variant: PhotoVariant,
) -> Result<Response, ApiError> {
    let blob = match service::get_photo_blob(db, storage, route_id, photo_id, user.id, variant).await {
        Ok(b) => b,
        Err(PhotoError::StillProcessing) => {
            let mut resp = ApiError::from(PhotoError::StillProcessing).into_response();
            resp.headers_mut().insert(
                header::CACHE_CONTROL,
                HeaderValue::from_static("no-store"),
            );
            return Ok(resp);
        }
        Err(other) => return Err(other.into()),
    };

    if let Some(inm) = req_headers
        .get(header::IF_NONE_MATCH)
        .and_then(|v| v.to_str().ok())
        && inm.trim() == blob.etag
    {
        let mut resp_headers = HeaderMap::new();
        resp_headers.insert(
            header::CACHE_CONTROL,
            HeaderValue::from_static(IMMUTABLE_PRIVATE_CACHE),
        );
        if let Ok(etag_val) = HeaderValue::from_str(&blob.etag) {
            resp_headers.insert(header::ETAG, etag_val);
        }
        return Ok((StatusCode::NOT_MODIFIED, resp_headers).into_response());
    }

    let mut resp_headers = HeaderMap::new();
    let ct = HeaderValue::from_str(&blob.mime)
        .unwrap_or_else(|_| HeaderValue::from_static("application/octet-stream"));
    resp_headers.insert(header::CONTENT_TYPE, ct);
    resp_headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static(IMMUTABLE_PRIVATE_CACHE),
    );
    if let Ok(etag_val) = HeaderValue::from_str(&blob.etag) {
        resp_headers.insert(header::ETAG, etag_val);
    }
    if let Some(filename) = blob.download_filename.as_deref()
        && let Some(cd) = build_attachment_disposition(filename)
    {
        resp_headers.insert(header::CONTENT_DISPOSITION, cd);
    }

    Ok((StatusCode::OK, resp_headers, blob.data).into_response())
}

fn build_attachment_disposition(filename: &str) -> Option<HeaderValue> {
    let ascii: String = filename
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_') {
                c
            } else {
                '_'
            }
        })
        .collect();
    let fallback = if ascii.is_empty() {
        "photo.jpg".to_string()
    } else {
        ascii
    };
    let encoded = percent_encode_utf8(filename);
    HeaderValue::from_str(&format!(
        "attachment; filename=\"{fallback}\"; filename*=UTF-8''{encoded}"
    ))
    .ok()
}

fn percent_encode_utf8(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for byte in input.as_bytes() {
        if byte.is_ascii_alphanumeric() || matches!(*byte, b'.' | b'-' | b'_') {
            out.push(*byte as char);
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}
