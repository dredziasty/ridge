use crate::storage::StorageError;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ReleaseError {
    #[error("Mobile release not found")]
    NotFound,

    #[error("Release artifact not found")]
    ArtifactNotFound,

    #[error("A release with this platform and version_code already exists")]
    DuplicateRelease,

    #[error("An artifact for this ABI already exists on this release")]
    DuplicateArtifact,

    #[error("Invalid release input: {0}")]
    InvalidInput(String),

    #[error("Invalid APK file: {0}")]
    InvalidApk(String),

    #[error("Uploaded file SHA-256 does not match expected checksum")]
    ChecksumMismatch,

    #[error("Uploaded APK exceeds maximum limit of {0} MB")]
    PayloadTooLarge(usize),

    #[error("Cannot delete the last remaining artifact; delete the release instead")]
    LastArtifactCannotBeDeleted,

    #[error("Release storage error")]
    Storage(#[from] StorageError),

    #[error("Database error")]
    Database(#[from] sqlx::Error),
}
