use ridge_core::error::RidgeError;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum DemError {
    #[error("{0}")]
    InvalidInput(String),
    #[error("{0}")]
    NotFound(String),
    #[error("Upstream DEM HTTP {status}: {message}")]
    Upstream { status: u16, message: String },
    #[error("Upstream DEM transport error: {0}")]
    Http(String),
    #[error("DEM decode error: {0}")]
    Decode(String),
    #[error("Internal DEM error: {0}")]
    Internal(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}

impl DemError {
    pub fn is_missing(&self) -> bool {
        matches!(
            self,
            Self::NotFound(_) | Self::Upstream { status: 404, .. }
        )
    }
}

impl From<RidgeError> for DemError {
    fn from(err: RidgeError) -> Self {
        match err {
            RidgeError::InvalidInput(m) => Self::InvalidInput(m),
            RidgeError::NotFound(m) => Self::NotFound(m),
            RidgeError::Upstream { status, message } => Self::Upstream { status, message },
            RidgeError::Http(m) => Self::Http(m.to_string()),
            other => Self::Internal(other.to_string()),
        }
    }
}
