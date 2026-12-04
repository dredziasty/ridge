use thiserror::Error;

#[derive(Debug, Error)]
pub enum PlaceError {
    #[error("{0}")]
    InvalidInput(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
