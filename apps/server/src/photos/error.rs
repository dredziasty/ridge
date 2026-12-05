use crate::{jobs::error::JobError, routes::error::RouteError, storage::StorageError};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum PhotoError {
    #[error(transparent)]
    Route(#[from] RouteError),
    #[error("Photo not found")]
    NotFound,
    #[error("Original photo file is not available")]
    OriginalNotFound,
    #[error("Photo is still being processed")]
    StillProcessing,
    #[error("{0}")]
    InvalidInput(String),
    #[error("{0}")]
    UnsupportedFormat(String),
    #[error("Photo exceeds maximum upload size of {0} MB")]
    PayloadTooLarge(usize),
    #[error("Image processing failed: {0}")]
    Processing(String),
    #[error("Photo storage failure")]
    BlobStorage(#[from] StorageError),
    #[error("Background job queue failure")]
    JobQueue(#[from] JobError),
    #[error("Database error")]
    Database(#[from] sqlx::Error),
}
