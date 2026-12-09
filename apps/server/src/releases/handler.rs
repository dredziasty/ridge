use super::{
    config::ReleaseConfig,
    dto::{
        LatestMobileReleaseResponseDto, LatestReleaseQuery, ListReleasesQuery, MobileReleaseDto,
        to_release_dto,
    },
    error::ReleaseError,
    service::{self, ReleaseDownloadStream},
};
use crate::{
    auth::{
        AuthState,
        cookies::{AuthTransport, check_csrf_headers, extract_session_token},
        crypto::constant_time_eq,
        error::AuthError,
        service as auth_service,
    },
    error::ApiError,
    storage::{ReleaseStorage, StorageError},
};
use axum::{
    Extension, Json,
    body::Body,
    extract::{Path, Query, Request, State},
    http::{HeaderMap, HeaderValue, Method, StatusCode, header},
    middleware::Next,
    response::{IntoResponse, Response},
};
use sqlx::PgPool;
use std::sync::Arc;
use tokio_util::io::ReaderStream;
use uuid::Uuid;

pub const RELEASE_TOKEN_HEADER: &str = "x-ridge-release-token";

impl From<ReleaseError> for ApiError {
    fn from(err: ReleaseError) -> Self {
        match err {
            ReleaseError::NotFound => {
                Self::not_found("release_not_found", "Wydanie aplikacji nie istnieje")
            }
            ReleaseError::ArtifactNotFound => {
                Self::not_found("artifact_not_found", "Plik instalacyjny nie istnieje")
            }
            ReleaseError::DuplicateRelease => Self::new(
                StatusCode::CONFLICT,
                "duplicate_release",
                "Wydanie o tym numerze kompilacji już istnieje",
            ),
            ReleaseError::DuplicateArtifact => Self::new(
                StatusCode::CONFLICT,
                "duplicate_artifact",
                "Plik dla tej architektury (ABI) jest już dodany do tego wydania",
            ),
            ReleaseError::InvalidInput(msg) => Self::bad_request("invalid_release_input", msg),
            ReleaseError::InvalidApk(msg) => Self::bad_request("invalid_apk", msg),
            ReleaseError::ChecksumMismatch => Self::bad_request(
                "checksum_mismatch",
                "Suma kontrolna SHA-256 przesłanego pliku nie zgadza się z oczekiwaną",
            ),
            ReleaseError::PayloadTooLarge(mb) => Self::new(
                StatusCode::PAYLOAD_TOO_LARGE,
                "release_too_large",
                format!("Plik APK przekracza dopuszczalny limit {mb} MB"),
            ),
            ReleaseError::LastArtifactCannotBeDeleted => Self::bad_request(
                "last_artifact",
                "Nie można usunąć jedynego pliku w wydaniu — usuń całe wydanie",
            ),
            ReleaseError::Storage(StorageError::NotFound) => {
                Self::not_found("artifact_file_missing", "Plik APK nie został znaleziony na dysku")
            }
            ReleaseError::Storage(StorageError::TooLarge { max_bytes }) => Self::new(
                StatusCode::PAYLOAD_TOO_LARGE,
                "release_too_large",
                format!(
                    "Plik APK przekracza dopuszczalny limit {} MB",
                    max_bytes / (1024 * 1024)
                ),
            ),
            ReleaseError::Storage(err) => {
                tracing::error!(error = %err, "Mobile release storage error");
                Self::internal()
            }
            ReleaseError::Database(sql_err) => Self::from_db(sql_err, "releases"),
        }
    }
}

/// Enforces strict separation between deploy-only APK publishing and admin inspection/cleanup:
/// - `POST` endpoints accept ONLY `X-Ridge-Release-Token` matching `RIDGE_RELEASE_UPLOAD_TOKEN`
///   (admin OIDC sessions cannot upload APKs from the web UI).
/// - `GET`, `PATCH`, and `DELETE` endpoints require an authenticated Admin OIDC session
///   and reject `X-Ridge-Release-Token`.
pub async fn require_deploy_token_for_publish_or_admin(
    State(auth_state): State<AuthState>,
    Extension(release_config): Extension<Arc<ReleaseConfig>>,
    mut req: Request,
    next: Next,
) -> Result<Response, ApiError> {
    if *req.method() == Method::POST {
        let Some(expected) = release_config.upload_token.as_deref() else {
            return Err(ApiError::forbidden(
                "release_publish_disabled",
                "Publishing mobile releases requires RIDGE_RELEASE_UPLOAD_TOKEN configured on the server",
            ));
        };
        let provided = req
            .headers()
            .get(RELEASE_TOKEN_HEADER)
            .and_then(|v| v.to_str().ok())
            .map(str::trim)
            .filter(|v| !v.is_empty())
            .ok_or_else(|| {
                ApiError::unauthorized(
                    "release_token_required",
                    "APK publishing is restricted to deployment automation via X-Ridge-Release-Token",
                )
            })?;
        if !constant_time_eq(provided.as_bytes(), expected.as_bytes()) {
            return Err(ApiError::unauthorized(
                "invalid_release_token",
                "Invalid release upload token",
            ));
        }
        return Ok(next.run(req).await);
    }

    if req.headers().contains_key(RELEASE_TOKEN_HEADER) {
        return Err(ApiError::forbidden(
            "release_token_post_only",
            "Release upload token is only allowed for POST publish endpoints",
        ));
    }

    let extracted = extract_session_token(req.headers(), auth_state.config.session_cookie_name());
    let is_bearer = matches!(extracted, Some((_, AuthTransport::Bearer)));

    if !is_bearer
        && matches!(
            *req.method(),
            Method::PUT | Method::PATCH | Method::DELETE
        )
    {
        check_csrf_headers(req.headers(), &auth_state.config)?;
    }

    let (raw_token, _transport) =
        extracted.ok_or(AuthError::Unauthorized("Not authenticated"))?;
    let user = auth_service::validate_session(&auth_state.db, &auth_state.config, &raw_token).await?;
    if !user.role.is_admin() {
        return Err(AuthError::Forbidden("Administrator privileges required").into());
    }

    tracing::Span::current().record("user.id", tracing::field::display(user.id));
    req.extensions_mut().insert(user);
    Ok(next.run(req).await)
}

pub async fn get_latest_release(
    State(db): State<PgPool>,
    Query(query): Query<LatestReleaseQuery>,
) -> Result<Json<LatestMobileReleaseResponseDto>, ApiError> {
    let latest = service::get_latest_release(&db, query.platform.as_deref())
        .await?
        .map(|release| to_release_dto(&release, query.abi.as_deref()));
    Ok(Json(LatestMobileReleaseResponseDto { latest }))
}

pub async fn list_releases(
    State(db): State<PgPool>,
    Query(query): Query<ListReleasesQuery>,
) -> Result<Json<Vec<MobileReleaseDto>>, ApiError> {
    let releases = service::list_releases(&db, query.platform.as_deref(), query.limit).await?;
    let dtos = releases
        .iter()
        .map(|r| to_release_dto(r, None))
        .collect();
    Ok(Json(dtos))
}

pub async fn download_latest_release(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    headers: HeaderMap,
    Query(query): Query<LatestReleaseQuery>,
) -> Result<Response, ApiError> {
    let stream = service::open_latest_download(
        &db,
        release_storage.as_ref(),
        query.platform.as_deref(),
        query.abi.as_deref(),
    )
    .await?;
    Ok(build_download_response(&headers, stream))
}

pub async fn download_artifact(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    headers: HeaderMap,
    Path((release_id, artifact_id)): Path<(Uuid, Uuid)>,
) -> Result<Response, ApiError> {
    let stream =
        service::open_artifact_download(&db, release_storage.as_ref(), release_id, artifact_id)
            .await?;
    Ok(build_download_response(&headers, stream))
}

fn build_download_response(req_headers: &HeaderMap, stream: ReleaseDownloadStream) -> Response {
    let etag = format!("\"{}\"", stream.sha256);
    if let Some(inm) = req_headers
        .get(header::IF_NONE_MATCH)
        .and_then(|v| v.to_str().ok())
        && inm.trim() == etag
    {
        let mut resp_headers = HeaderMap::new();
        resp_headers.insert(
            header::CACHE_CONTROL,
            HeaderValue::from_static("private, no-cache"),
        );
        if let Ok(val) = HeaderValue::from_str(&etag) {
            resp_headers.insert(header::ETAG, val);
        }
        return (StatusCode::NOT_MODIFIED, resp_headers).into_response();
    }

    let mut resp_headers = HeaderMap::new();
    let content_type = HeaderValue::from_str(&stream.mime_type)
        .unwrap_or_else(|_| HeaderValue::from_static("application/vnd.android.package-archive"));
    resp_headers.insert(header::CONTENT_TYPE, content_type);
    resp_headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("private, no-cache"),
    );
    if let Ok(len_val) = HeaderValue::from_str(&stream.size_bytes.to_string()) {
        resp_headers.insert(header::CONTENT_LENGTH, len_val);
    }
    if let Ok(etag_val) = HeaderValue::from_str(&etag) {
        resp_headers.insert(header::ETAG, etag_val);
    }
    if let Ok(sha_val) = HeaderValue::from_str(&stream.sha256) {
        resp_headers.insert("x-content-sha256", sha_val);
    }
    let disposition = format!("attachment; filename=\"{}\"", stream.file_name);
    if let Ok(cd_val) = HeaderValue::from_str(&disposition) {
        resp_headers.insert(header::CONTENT_DISPOSITION, cd_val);
    }

    let body = Body::from_stream(ReaderStream::with_capacity(stream.file, 64 * 1024));
    (StatusCode::OK, resp_headers, body).into_response()
}

#[cfg(test)]
#[path = "handler_tests.rs"]
mod tests;
