use super::entity::{MobileRelease, MobileReleaseArtifact};
use crate::storage::ReleaseStorageStats;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Clone, Serialize)]
pub struct MobileReleaseArtifactDto {
    pub id: Uuid,
    pub abi: String,
    pub file_name: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub mime_type: String,
    pub uploaded_at: String,
    pub download_url: String,
}

impl From<&MobileReleaseArtifact> for MobileReleaseArtifactDto {
    fn from(artifact: &MobileReleaseArtifact) -> Self {
        Self {
            id: artifact.id,
            abi: artifact.abi.clone(),
            file_name: artifact.file_name.clone(),
            size_bytes: artifact.size_bytes,
            sha256: artifact.sha256.clone(),
            mime_type: artifact.mime_type.clone(),
            uploaded_at: artifact.uploaded_at.to_rfc3339(),
            download_url: format!(
                "/mobile/releases/{}/artifacts/{}/download",
                artifact.release_id, artifact.id
            ),
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct MobileReleaseDto {
    pub id: Uuid,
    pub platform: String,
    pub version_name: String,
    pub version_code: i32,
    pub changelog: String,
    pub published_at: String,
    pub published_by_name: Option<String>,
    pub artifacts: Vec<MobileReleaseArtifactDto>,
    pub recommended_artifact: Option<MobileReleaseArtifactDto>,
}

pub fn to_release_dto(release: &MobileRelease, preferred_abi: Option<&str>) -> MobileReleaseDto {
    let recommended = select_recommended_artifact(&release.artifacts, preferred_abi)
        .map(MobileReleaseArtifactDto::from);
    MobileReleaseDto {
        id: release.id,
        platform: release.platform.clone(),
        version_name: release.version_name.clone(),
        version_code: release.version_code,
        changelog: release.changelog.clone(),
        published_at: release.published_at.to_rfc3339(),
        published_by_name: release.published_by_name.clone(),
        artifacts: release
            .artifacts
            .iter()
            .map(MobileReleaseArtifactDto::from)
            .collect(),
        recommended_artifact: recommended,
    }
}

pub fn select_recommended_artifact<'a>(
    artifacts: &'a [MobileReleaseArtifact],
    preferred_abi: Option<&str>,
) -> Option<&'a MobileReleaseArtifact> {
    if let Some(requested) = preferred_abi.map(str::trim).filter(|v| !v.is_empty())
        && let Some(exact) = artifacts.iter().find(|a| a.abi.eq_ignore_ascii_case(requested))
    {
        return Some(exact);
    }
    artifacts
        .iter()
        .find(|a| a.abi == "arm64-v8a")
        .or_else(|| artifacts.iter().find(|a| a.abi == "universal"))
        .or_else(|| artifacts.first())
}

#[derive(Debug, Serialize)]
pub struct LatestMobileReleaseResponseDto {
    pub latest: Option<MobileReleaseDto>,
}

#[derive(Debug, Serialize)]
pub struct ReleaseStorageStatsDto {
    pub storage_dir: String,
    pub dir_exists: bool,
    pub total_files: u64,
    pub total_bytes: u64,
    pub temp_files: u64,
    pub temp_bytes: u64,
}

impl From<ReleaseStorageStats> for ReleaseStorageStatsDto {
    fn from(s: ReleaseStorageStats) -> Self {
        Self {
            storage_dir: s.location,
            dir_exists: s.exists,
            total_files: s.total_files,
            total_bytes: s.total_bytes,
            temp_files: s.temp_files,
            temp_bytes: s.temp_bytes,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct AdminMobileReleasesResponseDto {
    pub releases: Vec<MobileReleaseDto>,
    pub storage: ReleaseStorageStatsDto,
    pub max_upload_mb: usize,
}

#[derive(Debug, Deserialize)]
pub struct LatestReleaseQuery {
    pub platform: Option<String>,
    pub abi: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct ListReleasesQuery {
    pub platform: Option<String>,
    pub limit: Option<i64>,
}

#[derive(Debug, Deserialize)]
pub struct UpdateMobileReleasePayload {
    pub changelog: String,
}
