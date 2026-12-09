use ridge_core::error::RidgeError;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum TileError {
    #[error("Provider not found")]
    NotFound,
    #[error("Vector trails archive is not available")]
    TrailsUnavailable,
    #[error("{0}")]
    Forbidden(&'static str),
    #[error("{0}")]
    InvalidInput(String),
    #[error("Upstream tile HTTP {status}: {message}")]
    Upstream { status: u16, message: String },
    #[error("Upstream tile error: {0}")]
    Http(String),
    #[error("Cache error: {0}")]
    Cache(#[from] ridge_cache::CacheError),
    #[error("Internal tile error: {0}")]
    Internal(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}

impl From<RidgeError> for TileError {
    fn from(err: RidgeError) -> Self {
        match err {
            RidgeError::NotFound(_) => Self::NotFound,
            RidgeError::Forbidden(_) => Self::Forbidden("Domain not allowed"),
            RidgeError::InvalidInput(m) => Self::InvalidInput(m),
            RidgeError::Upstream { status, message } => Self::Upstream { status, message },
            RidgeError::Http(m) => Self::Http(m.to_string()),
            other => Self::Internal(other.to_string()),
        }
    }
}
