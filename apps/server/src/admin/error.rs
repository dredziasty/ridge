use crate::auth::error::AuthError;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum AdminError {
    #[error("Cannot deactivate own admin account")]
    SelfDeactivation,
    #[error("User not found")]
    UserNotFound,
    #[error("Auth service error: {0}")]
    Auth(#[from] AuthError),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
