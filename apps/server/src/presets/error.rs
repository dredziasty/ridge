use thiserror::Error;

#[derive(Debug, Error)]
pub enum PresetError {
    #[error("Preset not found")]
    NotFound,
    #[error("{0}")]
    Forbidden(&'static str),
    #[error("{0}")]
    InvalidInput(String),
    #[error("{0}")]
    TooManyRequests(String),
    #[error("Internal preset error: {0}")]
    Internal(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
