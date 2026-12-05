pub mod local;

pub use local::LocalPhotoStorage;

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
    #[error("Storage I/O error")]
    Io(#[from] std::io::Error),
}

pub trait PhotoStorage: Send + Sync {
    fn put<'a>(&'a self, key: &'a str, data: Bytes) -> StorageFuture<'a, ()>;
    fn get<'a>(&'a self, key: &'a str) -> StorageFuture<'a, Bytes>;
    fn delete<'a>(&'a self, key: &'a str) -> StorageFuture<'a, ()>;
    fn delete_prefix<'a>(&'a self, prefix: &'a str) -> StorageFuture<'a, ()>;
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
