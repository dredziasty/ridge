use ridge_core::error::RidgeError;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum RoutingError {
    #[error("{0}")]
    InvalidInput(String),
    #[error("{0}")]
    NotFound(String),
    #[error("Internal routing error: {0}")]
    Internal(String),
}

impl From<RidgeError> for RoutingError {
    fn from(err: RidgeError) -> Self {
        match err {
            RidgeError::InvalidInput(m) => Self::InvalidInput(m),
            RidgeError::NotFound(m) => Self::NotFound(m),
            other => Self::Internal(other.to_string()),
        }
    }
}
