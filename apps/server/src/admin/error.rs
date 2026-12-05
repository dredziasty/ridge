use crate::{auth::error::AuthError, photos::error::PhotoError, storage::StorageError};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum AdminError {
    #[error("Cannot deactivate own admin account")]
    SelfDeactivation,
    #[error("User not found")]
    UserNotFound,
    #[error("Auth service error: {0}")]
    Auth(#[from] AuthError),
    #[error("Photo storage error: {0}")]
    PhotoStorage(#[from] StorageError),
    #[error("Photo service error: {0}")]
    Photos(#[from] PhotoError),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
