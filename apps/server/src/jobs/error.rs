use thiserror::Error;

#[derive(Debug, Error)]
pub enum JobError {
    #[error("Failed to serialize job payload")]
    Serialize(#[from] serde_json::Error),
    #[error("Job queue database error")]
    Database(#[from] sqlx::Error),
}
