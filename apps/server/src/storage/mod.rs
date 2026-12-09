pub mod local;
pub mod releases;

pub use local::LocalPhotoStorage;
pub use releases::{
    LocalReleaseStorage, ReleaseStorage, ReleaseStorageStats, StagedReleaseFile,
    release_artifact_key, release_prefix,
};

use bytes::Bytes;
use std::future::Future;
use std::pin::Pin;
use thiserror::Error;
use uuid::Uuid;

pub type StorageFuture<'a, T> = Pin<Box<dyn Future<Output = Result<T, StorageError>> + Send + 'a>>;

#[derive(Debug, Error)]
pub enum StorageError {
    #[error("Object not found")]
    NotFound,
    #[error("Invalid storage key: {0}")]
    InvalidKey(String),
    #[error("File exceeds maximum allowed size ({max_bytes} bytes)")]
    TooLarge { max_bytes: u64 },
    #[error("Storage I/O error")]
    Io(#[from] std::io::Error),
}

#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct StorageBucketStats {
    pub files: u64,
    pub bytes: u64,
}

impl StorageBucketStats {
    pub fn record(&mut self, bytes: u64) {
        self.files = self.files.saturating_add(1);
        self.bytes = self.bytes.saturating_add(bytes);
    }
}

#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct StorageUsageStats {
    pub location: String,
    pub exists: bool,
    pub total_files: u64,
    pub total_bytes: u64,
    pub route_dirs: u64,
    pub originals: StorageBucketStats,
    pub display: StorageBucketStats,
    pub thumbnails: StorageBucketStats,
    pub temp: StorageBucketStats,
    pub other: StorageBucketStats,
}

pub trait PhotoStorage: Send + Sync {
    fn put<'a>(&'a self, key: &'a str, data: Bytes) -> StorageFuture<'a, ()>;
    fn get<'a>(&'a self, key: &'a str) -> StorageFuture<'a, Bytes>;
    fn delete<'a>(&'a self, key: &'a str) -> StorageFuture<'a, ()>;
    fn delete_prefix<'a>(&'a self, prefix: &'a str) -> StorageFuture<'a, ()>;
    fn stats<'a>(&'a self) -> StorageFuture<'a, StorageUsageStats>;
}

pub fn photo_full_key(route_id: Uuid, photo_id: Uuid) -> String {
    format!("{route_id}/{photo_id}.webp")
}

pub fn photo_thumb_key(route_id: Uuid, photo_id: Uuid) -> String {
    format!("{route_id}/{photo_id}_thumb.webp")
}

pub fn photo_original_key(route_id: Uuid, photo_id: Uuid, ext: &str) -> String {
    format!("{route_id}/{photo_id}_orig.{ext}")
}

pub fn route_prefix(route_id: Uuid) -> String {
    route_id.to_string()
}

pub fn validate_relative_key(key: &str) -> Result<(), StorageError> {
    if key.is_empty() || key.starts_with('/') || key.ends_with('/') || key.contains('\\') {
        return Err(StorageError::InvalidKey(key.to_string()));
    }
    for segment in key.split('/') {
        if segment.is_empty()
            || segment == "."
            || segment == ".."
            || segment.starts_with('.')
            || segment.contains('\0')
            || segment.chars().any(|c| c.is_control())
        {
            return Err(StorageError::InvalidKey(key.to_string()));
        }
    }
    Ok(())
}
