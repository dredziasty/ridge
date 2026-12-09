use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MobilePlatform {
    Android,
    Ios,
}

impl MobilePlatform {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Android => "android",
            Self::Ios => "ios",
        }
    }

    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "android" => Some(Self::Android),
            "ios" => Some(Self::Ios),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AndroidAbi {
    Arm64V8a,
    ArmeabiV7a,
    X86_64,
    Universal,
}

impl AndroidAbi {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Arm64V8a => "arm64-v8a",
            Self::ArmeabiV7a => "armeabi-v7a",
            Self::X86_64 => "x86_64",
            Self::Universal => "universal",
        }
    }

    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "arm64-v8a" | "arm64" => Some(Self::Arm64V8a),
            "armeabi-v7a" | "armeabi" | "arm" => Some(Self::ArmeabiV7a),
            "x86_64" | "x64" => Some(Self::X86_64),
            "universal" => Some(Self::Universal),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, sqlx::FromRow)]
pub struct MobileReleaseRow {
    pub id: Uuid,
    pub platform: String,
    pub version_name: String,
    pub version_code: i32,
    pub changelog: String,
    pub published_by_name: Option<String>,
    pub published_at: DateTime<Utc>,
}

#[derive(Debug, Clone, sqlx::FromRow)]
pub struct MobileReleaseArtifactRow {
    pub id: Uuid,
    pub release_id: Uuid,
    pub abi: String,
    pub file_name: String,
    pub storage_key: String,
    pub size_bytes: i64,
    pub sha256: String,
    pub mime_type: String,
    pub uploaded_at: DateTime<Utc>,
}

#[derive(Debug, Clone)]
pub struct MobileReleaseArtifact {
    pub id: Uuid,
    pub release_id: Uuid,
    pub abi: String,
    pub file_name: String,
    pub storage_key: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub mime_type: String,
    pub uploaded_at: DateTime<Utc>,
}

impl From<MobileReleaseArtifactRow> for MobileReleaseArtifact {
    fn from(row: MobileReleaseArtifactRow) -> Self {
        Self {
            id: row.id,
            release_id: row.release_id,
            abi: row.abi,
            file_name: row.file_name,
            storage_key: row.storage_key,
            size_bytes: u64::try_from(row.size_bytes).unwrap_or(0),
            sha256: row.sha256,
            mime_type: row.mime_type,
            uploaded_at: row.uploaded_at,
        }
    }
}

#[derive(Debug, Clone)]
pub struct MobileRelease {
    pub id: Uuid,
    pub platform: String,
    pub version_name: String,
    pub version_code: i32,
    pub changelog: String,
    pub published_by_name: Option<String>,
    pub published_at: DateTime<Utc>,
    pub artifacts: Vec<MobileReleaseArtifact>,
}

pub struct InsertReleaseParams<'a> {
    pub id: Uuid,
    pub platform: &'a str,
    pub version_name: &'a str,
    pub version_code: i32,
    pub changelog: &'a str,
    pub published_by: Option<Uuid>,
}

pub struct InsertArtifactParams<'a> {
    pub id: Uuid,
    pub release_id: Uuid,
    pub abi: &'a str,
    pub file_name: &'a str,
    pub storage_key: &'a str,
    pub size_bytes: i64,
    pub sha256: &'a str,
    pub mime_type: &'a str,
}
