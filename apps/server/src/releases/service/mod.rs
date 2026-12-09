mod publish;

pub use publish::{
    AttachArtifactInput, PublishReleaseInput, attach_artifact, delete_artifact, delete_release,
    publish_release, update_changelog,
};

use super::{
    dto::select_recommended_artifact,
    entity::{AndroidAbi, MobilePlatform, MobileRelease, MobileReleaseArtifact, MobileReleaseRow},
    error::ReleaseError,
    repo,
};
use crate::storage::{ReleaseStorage, ReleaseStorageStats};
use sqlx::PgPool;
use std::collections::HashMap;
use tokio::fs::File;
use uuid::Uuid;

const MAX_VERSION_NAME_LEN: usize = 32;
const MAX_CHANGELOG_BYTES: usize = 8 * 1024;
const MAX_LIST_LIMIT: i64 = 50;

pub struct ReleaseDownloadStream {
    pub file: File,
    pub size_bytes: u64,
    pub file_name: String,
    pub mime_type: String,
    pub sha256: String,
}

pub fn validate_version_name(raw: &str) -> Result<String, ReleaseError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.len() > MAX_VERSION_NAME_LEN {
        return Err(ReleaseError::InvalidInput(
            "Version name must be between 1 and 32 characters".to_string(),
        ));
    }
    let (core, pre) = match trimmed.split_once('-') {
        Some((c, p)) => (c, Some(p)),
        None => (trimmed, None),
    };
    let parts: Vec<&str> = core.split('.').collect();
    if parts.len() != 3
        || parts
            .iter()
            .any(|p| p.is_empty() || !p.bytes().all(|b| b.is_ascii_digit()))
    {
        return Err(ReleaseError::InvalidInput(
            "Version name must follow semantic version format (e.g. 1.0.0 or 1.2.0-beta.1)"
                .to_string(),
        ));
    }
    if let Some(suffix) = pre
        && (suffix.is_empty()
            || !suffix
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b == b'.' || b == b'-'))
    {
        return Err(ReleaseError::InvalidInput(
            "Version prerelease suffix contains invalid characters".to_string(),
        ));
    }
    Ok(trimmed.to_string())
}

pub fn validate_changelog(raw: &str) -> Result<String, ReleaseError> {
    let trimmed = raw.trim();
    if trimmed.len() > MAX_CHANGELOG_BYTES {
        return Err(ReleaseError::InvalidInput(format!(
            "Changelog exceeds maximum length of {MAX_CHANGELOG_BYTES} bytes"
        )));
    }
    Ok(trimmed.to_string())
}

pub fn normalize_expected_sha256(raw: Option<&str>) -> Result<Option<String>, ReleaseError> {
    let Some(val) = raw.map(str::trim).filter(|s| !s.is_empty()) else {
        return Ok(None);
    };
    let lower = val.to_ascii_lowercase();
    if lower.len() != 64 || !lower.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(ReleaseError::InvalidInput(
            "Expected SHA-256 must be a 64-character hex string".to_string(),
        ));
    }
    Ok(Some(lower))
}

pub fn build_download_filename(version_name: &str, abi: &str) -> String {
    format!("ridge-v{version_name}-{abi}.apk")
}

pub async fn get_latest_release(
    db: &PgPool,
    platform_raw: Option<&str>,
) -> Result<Option<MobileRelease>, ReleaseError> {
    let platform = parse_platform(platform_raw.unwrap_or("android"))?;
    let Some(row) = repo::find_latest_release(db, platform.as_str()).await? else {
        return Ok(None);
    };
    let mut hydrated = hydrate_releases(db, vec![row]).await?;
    Ok(hydrated.pop())
}

pub async fn list_releases(
    db: &PgPool,
    platform_raw: Option<&str>,
    limit: Option<i64>,
) -> Result<Vec<MobileRelease>, ReleaseError> {
    let platform = match platform_raw.map(str::trim).filter(|s| !s.is_empty()) {
        Some(raw) => Some(parse_platform(raw)?.as_str()),
        None => None,
    };
    let clamped = limit.unwrap_or(20).clamp(1, MAX_LIST_LIMIT);
    let rows = repo::list_releases(db, platform, clamped).await?;
    hydrate_releases(db, rows).await
}

pub async fn open_artifact_download(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    release_id: Uuid,
    artifact_id: Uuid,
) -> Result<ReleaseDownloadStream, ReleaseError> {
    let artifact = repo::find_artifact(db, release_id, artifact_id)
        .await?
        .ok_or(ReleaseError::ArtifactNotFound)?;
    let (file, size_bytes) = storage.open_read(&artifact.storage_key).await?;
    Ok(ReleaseDownloadStream {
        file,
        size_bytes,
        file_name: artifact.file_name,
        mime_type: artifact.mime_type,
        sha256: artifact.sha256,
    })
}

pub async fn open_latest_download(
    db: &PgPool,
    storage: &dyn ReleaseStorage,
    platform_raw: Option<&str>,
    preferred_abi: Option<&str>,
) -> Result<ReleaseDownloadStream, ReleaseError> {
    let release = get_latest_release(db, platform_raw)
        .await?
        .ok_or(ReleaseError::NotFound)?;
    let artifact = select_recommended_artifact(&release.artifacts, preferred_abi)
        .ok_or(ReleaseError::ArtifactNotFound)?;
    let (file, size_bytes) = storage.open_read(&artifact.storage_key).await?;
    Ok(ReleaseDownloadStream {
        file,
        size_bytes,
        file_name: artifact.file_name.clone(),
        mime_type: artifact.mime_type.clone(),
        sha256: artifact.sha256.clone(),
    })
}

pub async fn get_storage_stats(
    storage: &dyn ReleaseStorage,
) -> Result<ReleaseStorageStats, ReleaseError> {
    Ok(storage.stats().await?)
}

pub(super) async fn hydrate_releases(
    db: &PgPool,
    rows: Vec<MobileReleaseRow>,
) -> Result<Vec<MobileRelease>, ReleaseError> {
    let ids: Vec<Uuid> = rows.iter().map(|r| r.id).collect();
    let artifact_rows = repo::list_artifacts_for_releases(db, &ids).await?;
    let mut by_release: HashMap<Uuid, Vec<MobileReleaseArtifact>> = HashMap::new();
    for a in artifact_rows {
        by_release.entry(a.release_id).or_default().push(a.into());
    }
    Ok(rows
        .into_iter()
        .map(|row| {
            let artifacts = by_release.remove(&row.id).unwrap_or_default();
            MobileRelease {
                id: row.id,
                platform: row.platform,
                version_name: row.version_name,
                version_code: row.version_code,
                changelog: row.changelog,
                published_by_name: row.published_by_name,
                published_at: row.published_at,
                artifacts,
            }
        })
        .collect())
}

pub(super) fn parse_platform(raw: &str) -> Result<MobilePlatform, ReleaseError> {
    MobilePlatform::parse(raw).ok_or_else(|| {
        ReleaseError::InvalidInput("Unsupported platform (expected 'android')".to_string())
    })
}

pub(super) fn parse_abi(raw: &str) -> Result<AndroidAbi, ReleaseError> {
    AndroidAbi::parse(raw).ok_or_else(|| {
        ReleaseError::InvalidInput(
            "Unsupported ABI (expected arm64-v8a, armeabi-v7a, x86_64, or universal)".to_string(),
        )
    })
}

#[cfg(test)]
mod tests;
