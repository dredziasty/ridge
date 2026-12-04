#[derive(Debug, thiserror::Error)]
pub enum CacheError {
    #[error("Cache I/O error ({context}): {source}")]
    Io {
        context: &'static str,
        #[source]
        source: std::io::Error,
    },
    #[error("Cache storage error ({context}): {message}")]
    Storage {
        context: &'static str,
        message: String,
    },
    #[error("Cache codec error ({context}): {source}")]
    Codec {
        context: &'static str,
        #[source]
        source: serde_json::Error,
    },
    #[error("Cache background task failed: {0}")]
    TaskJoin(String),
}

impl CacheError {
    pub fn storage(context: &'static str, err: impl std::fmt::Display) -> Self {
        Self::Storage {
            context,
            message: err.to_string(),
        }
    }
}
