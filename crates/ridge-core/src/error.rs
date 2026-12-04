use crate::routing::RoutingError;

#[derive(Debug, thiserror::Error)]
pub enum RidgeError {
    #[cfg(feature = "http-client")]
    #[error("Network error: {0}")]
    Http(#[from] reqwest::Error),
    #[error("Routing error: {0}")]
    Routing(#[from] RoutingError),
    #[error("Not found: {0}")]
    NotFound(String),
    #[error("Invalid input: {0}")]
    InvalidInput(String),
    #[error("Forbidden: {0}")]
    Forbidden(String),
    #[error("Internal error: {0}")]
    Internal(String),
    #[error("Upstream provider error ({status}): {message}")]
    Upstream { status: u16, message: String },
}
