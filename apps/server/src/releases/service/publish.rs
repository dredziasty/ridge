use super::{
    build_download_filename, hydrate_releases, normalize_expected_sha256, parse_abi,
    parse_platform, validate_changelog, validate_version_name,
};
use crate::{
    realtime::{EVENT_MOBILE_RELEASES_CHANGED, RealtimeHub},
    releases::{
        apk_verify,
        config::ReleaseConfig,
        entity::{InsertArtifactParams, InsertReleaseParams, MobilePlatform, MobileRelease},
        error::ReleaseError,
        repo,
    },
    storage::{ReleaseStorage, StagedReleaseFile, release_artifact_key, release_prefix},
};
use sqlx::PgPool;
use uuid::Uuid;

const ANDROID_APK_MIME: &str = "application/vnd.android.package-archive";

pub struct PublishReleaseInput {
    pub platform: String,
    pub version_name: String,
    pub version_code: i32,
    pub abi: String,
    pub changelog: String,
    pub expected_sha256: Option<String>,
    pub published_by: Option<Uuid>,
    pub staged: StagedReleaseFile,
}

pub struct AttachArtifactInput {
    pub release_id: Uuid,
    pub abi: String,
    pub expected_sha256: Option<String>,
    pub staged: StagedReleaseFile,
}

pub async fn publish_release(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    realtime: &RealtimeHub,
    config: &ReleaseConfig,
    exclude_client_id: Option<&str>,
    input: PublishReleaseInput,
) -> Result<MobileRelease, ReleaseError> {
    let temp_path = input.staged.temp_path.clone();
    let result = publish_release_inner(db, storage, config, input).await;
    if result.is_err() {
        let _ = storage.discard_temp(&temp_path).await;
    } else {
        realtime.notify_all_excluding(exclude_client_id, EVENT_MOBILE_RELEASES_CHANGED);
    }
    result
}

async fn publish_release_inner(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    config: &ReleaseConfig,
    input: PublishReleaseInput,
) -> Result<MobileRelease, ReleaseError> {
    let platform = parse_platform(&input.platform)?;
    if platform != MobilePlatform::Android {
        return Err(ReleaseError::InvalidInput(
            "Only Android releases are currently supported".to_string(),
        ));
    }
    let version_name = validate_version_name(&input.version_name)?;
    if input.version_code <= 0 {
        return Err(ReleaseError::InvalidInput(
            "version_code must be a positive integer".to_string(),
        ));
    }
    let abi = parse_abi(&input.abi)?;
    let changelog = validate_changelog(&input.changelog)?;
    let expected_sha = normalize_expected_sha256(input.expected_sha256.as_deref())?;

    verify_staged_apk(&input.staged, expected_sha.as_deref(), config).await?;

    let release_id = Uuid::now_v7();
    let artifact_id = Uuid::now_v7();
    let storage_key = release_artifact_key(platform.as_str(), release_id, abi.as_str());
    let file_name = build_download_filename(&version_name, abi.as_str());
    let size_bytes = i64::try_from(input.staged.size_bytes)
        .map_err(|_| ReleaseError::PayloadTooLarge(config.max_upload_mb()))?;

    storage.commit(&input.staged.temp_path, &storage_key).await?;

    let mut tx = db.begin().await?;
    let insert_res = async {
        repo::insert_release_tx(
            &mut tx,
            &InsertReleaseParams {
                id: release_id,
                platform: platform.as_str(),
                version_name: &version_name,
                version_code: input.version_code,
                changelog: &changelog,
                published_by: input.published_by,
            },
        )
        .await?;
        repo::insert_artifact_tx(
            &mut tx,
            &InsertArtifactParams {
                id: artifact_id,
                release_id,
                abi: abi.as_str(),
                file_name: &file_name,
                storage_key: &storage_key,
                size_bytes,
                sha256: &input.staged.sha256,
                mime_type: ANDROID_APK_MIME,
            },
        )
        .await?;
        tx.commit().await
    }
    .await;

    if let Err(err) = insert_res {
        let _ = storage
            .delete_prefix(&release_prefix(platform.as_str(), release_id))
            .await;
        return Err(map_unique_sql_error(err, ReleaseError::DuplicateRelease));
    }

    let row = repo::find_release_by_id(db, release_id)
        .await?
        .ok_or(ReleaseError::NotFound)?;
    let mut hydrated = hydrate_releases(db, vec![row]).await?;
    hydrated.pop().ok_or(ReleaseError::NotFound)
}

pub async fn attach_artifact(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    realtime: &RealtimeHub,
    config: &ReleaseConfig,
    exclude_client_id: Option<&str>,
    input: AttachArtifactInput,
) -> Result<MobileRelease, ReleaseError> {
    let temp_path = input.staged.temp_path.clone();
    let result = attach_artifact_inner(db, storage, config, input).await;
    if result.is_err() {
        let _ = storage.discard_temp(&temp_path).await;
    } else {
        realtime.notify_all_excluding(exclude_client_id, EVENT_MOBILE_RELEASES_CHANGED);
    }
    result
}

async fn attach_artifact_inner(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    config: &ReleaseConfig,
    input: AttachArtifactInput,
) -> Result<MobileRelease, ReleaseError> {
    let release = repo::find_release_by_id(db, input.release_id)
        .await?
        .ok_or(ReleaseError::NotFound)?;
    if release.platform != MobilePlatform::Android.as_str() {
        return Err(ReleaseError::InvalidInput(
            "Only Android releases are currently supported".to_string(),
        ));
    }
    let abi = parse_abi(&input.abi)?;
    let expected_sha = normalize_expected_sha256(input.expected_sha256.as_deref())?;
    verify_staged_apk(&input.staged, expected_sha.as_deref(), config).await?;

    let artifact_id = Uuid::now_v7();
    let storage_key = release_artifact_key(&release.platform, release.id, abi.as_str());
    let file_name = build_download_filename(&release.version_name, abi.as_str());
    let size_bytes = i64::try_from(input.staged.size_bytes)
        .map_err(|_| ReleaseError::PayloadTooLarge(config.max_upload_mb()))?;

    storage.commit(&input.staged.temp_path, &storage_key).await?;

    let insert_res = repo::insert_artifact(
        db,
        &InsertArtifactParams {
            id: artifact_id,
            release_id: release.id,
            abi: abi.as_str(),
            file_name: &file_name,
            storage_key: &storage_key,
            size_bytes,
            sha256: &input.staged.sha256,
            mime_type: ANDROID_APK_MIME,
        },
    )
    .await;

    if let Err(err) = insert_res {
        let _ = storage.delete(&storage_key).await;
        return Err(map_unique_sql_error(err, ReleaseError::DuplicateArtifact));
    }

    let mut hydrated = hydrate_releases(db, vec![release]).await?;
    hydrated.pop().ok_or(ReleaseError::NotFound)
}

pub async fn update_changelog(
    db: &PgPool,
    realtime: &RealtimeHub,
    exclude_client_id: Option<&str>,
    release_id: Uuid,
    changelog_raw: &str,
) -> Result<MobileRelease, ReleaseError> {
    let changelog = validate_changelog(changelog_raw)?;
    let updated = repo::update_changelog(db, release_id, &changelog).await?;
    if !updated {
        return Err(ReleaseError::NotFound);
    }
    realtime.notify_all_excluding(exclude_client_id, EVENT_MOBILE_RELEASES_CHANGED);
    let row = repo::find_release_by_id(db, release_id)
        .await?
        .ok_or(ReleaseError::NotFound)?;
    let mut hydrated = hydrate_releases(db, vec![row]).await?;
    hydrated.pop().ok_or(ReleaseError::NotFound)
}

pub async fn delete_release(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    realtime: &RealtimeHub,
    exclude_client_id: Option<&str>,
    release_id: Uuid,
) -> Result<(), ReleaseError> {
    let release = repo::find_release_by_id(db, release_id)
        .await?
        .ok_or(ReleaseError::NotFound)?;
    let deleted = repo::delete_release(db, release_id).await?;
    if !deleted {
        return Err(ReleaseError::NotFound);
    }
    if let Err(err) = storage
        .delete_prefix(&release_prefix(&release.platform, release.id))
        .await
    {
        tracing::warn!(error = %err, %release_id, "Failed to clean up deleted release files");
    }
    realtime.notify_all_excluding(exclude_client_id, EVENT_MOBILE_RELEASES_CHANGED);
    Ok(())
}

pub async fn delete_artifact(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    realtime: &RealtimeHub,
    exclude_client_id: Option<&str>,
    release_id: Uuid,
    artifact_id: Uuid,
) -> Result<(), ReleaseError> {
    let artifact = repo::find_artifact(db, release_id, artifact_id)
        .await?
        .ok_or(ReleaseError::ArtifactNotFound)?;
    let count = repo::count_release_artifacts(db, release_id).await?;
    if count <= 1 {
        return Err(ReleaseError::LastArtifactCannotBeDeleted);
    }
    let deleted = repo::delete_artifact(db, release_id, artifact_id).await?;
    if !deleted {
        return Err(ReleaseError::ArtifactNotFound);
    }
    if let Err(err) = storage.delete(&artifact.storage_key).await {
        tracing::warn!(error = %err, %release_id, %artifact_id, "Failed to clean up deleted artifact");
    }
    realtime.notify_all_excluding(exclude_client_id, EVENT_MOBILE_RELEASES_CHANGED);
    Ok(())
}

async fn verify_staged_apk(
    staged: &StagedReleaseFile,
    expected_sha256: Option<&str>,
    config: &ReleaseConfig,
) -> Result<(), ReleaseError> {
    if staged.size_bytes == 0 {
        return Err(ReleaseError::InvalidApk("Uploaded APK file is empty".to_string()));
    }
    if staged.size_bytes > config.max_upload_bytes as u64 {
        return Err(ReleaseError::PayloadTooLarge(config.max_upload_mb()));
    }
    if let Some(expected) = expected_sha256
        && staged.sha256 != expected
    {
        return Err(ReleaseError::ChecksumMismatch);
    }
    let verify_path = staged.temp_path.clone();
    tokio::task::spawn_blocking(move || apk_verify::verify_android_apk(&verify_path))
        .await
        .map_err(|err| ReleaseError::InvalidApk(format!("APK verification task failed: {err}")))??;
    Ok(())
}

fn map_unique_sql_error(err: sqlx::Error, duplicate_err: ReleaseError) -> ReleaseError {
    if let sqlx::Error::Database(ref db_err) = err
        && db_err.code().as_deref() == Some("23505")
    {
        return duplicate_err;
    }
    ReleaseError::Database(err)
}
