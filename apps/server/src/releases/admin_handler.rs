use super::{
    config::ReleaseConfig,
    dto::{
        AdminMobileReleasesResponseDto, MobileReleaseDto, ReleaseStorageStatsDto,
        UpdateMobileReleasePayload, to_release_dto,
    },
    error::ReleaseError,
    handler::ReleasePublisher,
    service::{self, AttachArtifactInput, PublishReleaseInput},
};
use crate::{
    error::ApiError,
    realtime::{ClientId, RealtimeHub},
    storage::{ReleaseStorage, StagedReleaseFile},
};
use axum::{
    Extension, Json,
    extract::{Multipart, Path, State},
    http::StatusCode,
};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

struct ParsedReleaseMultipart {
    platform: String,
    version_name: Option<String>,
    version_code: Option<i32>,
    abi: String,
    changelog: String,
    expected_sha256: Option<String>,
    staged: Option<StagedReleaseFile>,
}

pub async fn list_admin_releases(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    Extension(config): Extension<Arc<ReleaseConfig>>,
) -> Result<Json<AdminMobileReleasesResponseDto>, ApiError> {
    let releases = service::list_releases(&db, None, Some(50)).await?;
    let stats = service::get_storage_stats(release_storage.as_ref()).await?;
    Ok(Json(AdminMobileReleasesResponseDto {
        releases: releases.iter().map(|r| to_release_dto(r, None)).collect(),
        storage: ReleaseStorageStatsDto::from(stats),
        max_upload_mb: config.max_upload_mb(),
    }))
}

pub async fn publish_release(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    State(realtime): State<Arc<RealtimeHub>>,
    Extension(config): Extension<Arc<ReleaseConfig>>,
    Extension(publisher): Extension<ReleasePublisher>,
    client_id: ClientId,
    multipart: Multipart,
) -> Result<(StatusCode, Json<MobileReleaseDto>), ApiError> {
    let parsed = parse_release_multipart(multipart, release_storage.as_ref(), &config).await?;
    let Some(staged) = parsed.staged else {
        return Err(ApiError::bad_request(
            "missing_apk_file",
            "Wymagane jest przesłanie pliku APK w polu 'file'",
        ));
    };
    let version_name = match parsed.version_name {
        Some(v) => v,
        None => {
            let _ = release_storage.discard_temp(&staged.temp_path).await;
            return Err(ApiError::bad_request(
                "missing_version_name",
                "Wymagane jest pole 'version_name' (np. 1.0.0)",
            ));
        }
    };
    let version_code = match parsed.version_code {
        Some(v) => v,
        None => {
            let _ = release_storage.discard_temp(&staged.temp_path).await;
            return Err(ApiError::bad_request(
                "missing_version_code",
                "Wymagane jest pole 'version_code' (dodatnia liczba całkowita)",
            ));
        }
    };

    let release = service::publish_release(
        &db,
        release_storage.as_ref(),
        realtime.as_ref(),
        &config,
        client_id.as_deref(),
        PublishReleaseInput {
            platform: parsed.platform,
            version_name,
            version_code,
            abi: parsed.abi,
            changelog: parsed.changelog,
            expected_sha256: parsed.expected_sha256,
            published_by: publisher.user_id(),
            staged,
        },
    )
    .await?;

    Ok((StatusCode::CREATED, Json(to_release_dto(&release, None))))
}

pub async fn attach_artifact(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    State(realtime): State<Arc<RealtimeHub>>,
    Extension(config): Extension<Arc<ReleaseConfig>>,
    client_id: ClientId,
    Path(release_id): Path<Uuid>,
    multipart: Multipart,
) -> Result<(StatusCode, Json<MobileReleaseDto>), ApiError> {
    let parsed = parse_release_multipart(multipart, release_storage.as_ref(), &config).await?;
    let Some(staged) = parsed.staged else {
        return Err(ApiError::bad_request(
            "missing_apk_file",
            "Wymagane jest przesłanie pliku APK w polu 'file'",
        ));
    };

    let release = service::attach_artifact(
        &db,
        release_storage.as_ref(),
        realtime.as_ref(),
        &config,
        client_id.as_deref(),
        AttachArtifactInput {
            release_id,
            abi: parsed.abi,
            expected_sha256: parsed.expected_sha256,
            staged,
        },
    )
    .await?;

    Ok((StatusCode::CREATED, Json(to_release_dto(&release, None))))
}

pub async fn update_release(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
    Path(release_id): Path<Uuid>,
    Json(payload): Json<UpdateMobileReleasePayload>,
) -> Result<Json<MobileReleaseDto>, ApiError> {
    let release = service::update_changelog(
        &db,
        realtime.as_ref(),
        client_id.as_deref(),
        release_id,
        &payload.changelog,
    )
    .await?;
    Ok(Json(to_release_dto(&release, None)))
}

pub async fn delete_release(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
    Path(release_id): Path<Uuid>,
) -> Result<StatusCode, ApiError> {
    service::delete_release(
        &db,
        release_storage.as_ref(),
        realtime.as_ref(),
        client_id.as_deref(),
        release_id,
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_artifact(
    State(db): State<PgPool>,
    State(release_storage): State<Arc<dyn ReleaseStorage>>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
    Path((release_id, artifact_id)): Path<(Uuid, Uuid)>,
) -> Result<StatusCode, ApiError> {
    service::delete_artifact(
        &db,
        release_storage.as_ref(),
        realtime.as_ref(),
        client_id.as_deref(),
        release_id,
        artifact_id,
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn parse_release_multipart(
    multipart: Multipart,
    storage: &dyn ReleaseStorage,
    config: &ReleaseConfig,
) -> Result<ParsedReleaseMultipart, ApiError> {
    let mut parsed = ParsedReleaseMultipart {
        platform: "android".to_string(),
        version_name: None,
        version_code: None,
        abi: "arm64-v8a".to_string(),
        changelog: String::new(),
        expected_sha256: None,
        staged: None,
    };

    if let Err(err) = parse_release_multipart_fields(multipart, storage, config, &mut parsed).await {
        if let Some(staged) = parsed.staged.take() {
            let _ = storage.discard_temp(&staged.temp_path).await;
        }
        return Err(err);
    }

    Ok(parsed)
}

async fn parse_release_multipart_fields(
    mut multipart: Multipart,
    storage: &dyn ReleaseStorage,
    config: &ReleaseConfig,
    parsed: &mut ParsedReleaseMultipart,
) -> Result<(), ApiError> {

    while let Some(mut field) = multipart.next_field().await.map_err(|err| {
        ApiError::bad_request("invalid_multipart", format!("Błąd uploadu: {err}"))
    })? {
        let Some(name) = field.name().map(str::to_string) else {
            continue;
        };
        match name.as_str() {
            "platform" => {
                parsed.platform = read_text_field(field, 32).await?;
            }
            "version_name" => {
                parsed.version_name = Some(read_text_field(field, 64).await?);
            }
            "version_code" => {
                let raw = read_text_field(field, 32).await?;
                let code = raw.trim().parse::<i32>().map_err(|_| {
                    ApiError::bad_request(
                        "invalid_version_code",
                        "Pole 'version_code' musi być liczbą całkowitą",
                    )
                })?;
                parsed.version_code = Some(code);
            }
            "abi" => {
                parsed.abi = read_text_field(field, 32).await?;
            }
            "changelog" => {
                parsed.changelog = read_text_field(field, 16 * 1024).await?;
            }
            "sha256" => {
                parsed.expected_sha256 = Some(read_text_field(field, 128).await?);
            }
            "file" => {
                if let Some(prev) = parsed.staged.take() {
                    let _ = storage.discard_temp(&prev.temp_path).await;
                }
                let mut writer = storage
                    .begin_write(config.max_upload_bytes as u64)
                    .await
                    .map_err(ReleaseError::from)?;
                loop {
                    match field.chunk().await {
                        Ok(Some(chunk)) => {
                            if let Err(err) = writer.write_chunk(&chunk).await {
                                let _ = writer.abort().await;
                                return Err(ReleaseError::from(err).into());
                            }
                        }
                        Ok(None) => break,
                        Err(err) => {
                            let _ = writer.abort().await;
                            return Err(ApiError::bad_request(
                                "invalid_multipart",
                                format!("Błąd odczytu strumienia APK: {err}"),
                            ));
                        }
                    }
                }
                let staged = writer.finish().await.map_err(ReleaseError::from)?;
                parsed.staged = Some(staged);
            }
            _ => {}
        }
    }

    Ok(())
}

async fn read_text_field(
    field: axum::extract::multipart::Field<'_>,
    max_len: usize,
) -> Result<String, ApiError> {
    let text = field.text().await.map_err(|err| {
        ApiError::bad_request("invalid_multipart", format!("Błąd odczytu pola: {err}"))
    })?;
    if text.len() > max_len {
        return Err(ApiError::bad_request(
            "field_too_large",
            "Pole formularza przekracza dopuszczalną długość",
        ));
    }
    Ok(text)
}
