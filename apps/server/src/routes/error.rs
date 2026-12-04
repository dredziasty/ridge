use crate::{dem::error::DemError, places::error::PlaceError};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum RouteError {
    #[error("{0}")]
    NotFound(&'static str),
    #[error("{0}")]
    Forbidden(&'static str),
    #[error("{0}")]
    InvalidInput(String),
    #[error("{0}")]
    TooManyRequests(String),
    #[error(transparent)]
    Dem(#[from] DemError),
    #[error(transparent)]
    Place(#[from] PlaceError),
    #[error("Internal route error: {0}")]
    Internal(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
