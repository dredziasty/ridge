use std::path::PathBuf;

const DEFAULT_MAX_UPLOAD_MB: usize = 95;
const MIN_UPLOAD_MB: usize = 10;
const MAX_UPLOAD_MB: usize = 95;
const MIN_UPLOAD_TOKEN_LEN: usize = 32;

#[derive(Debug, Clone)]
pub struct ReleaseConfig {
    pub storage_dir: PathBuf,
    pub max_upload_bytes: usize,
    pub upload_token: Option<String>,
}

impl Default for ReleaseConfig {
    fn default() -> Self {
        Self {
            storage_dir: PathBuf::from("data/releases"),
            max_upload_bytes: DEFAULT_MAX_UPLOAD_MB * 1024 * 1024,
            upload_token: None,
        }
    }
}

impl ReleaseConfig {
    pub fn from_env() -> Self {
        let storage_dir = std::env::var("RIDGE_RELEASES_DIR")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("data/releases"));

        let max_upload_mb = std::env::var("RIDGE_RELEASE_MAX_UPLOAD_MB")
            .ok()
            .and_then(|v| v.trim().parse::<usize>().ok())
            .unwrap_or(DEFAULT_MAX_UPLOAD_MB)
            .clamp(MIN_UPLOAD_MB, MAX_UPLOAD_MB);

        let upload_token = std::env::var("RIDGE_RELEASE_UPLOAD_TOKEN")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .and_then(|token| {
                if token.len() < MIN_UPLOAD_TOKEN_LEN
                    || token.chars().any(|c| c.is_control() || c.is_whitespace())
                {
                    tracing::warn!(
                        min_len = MIN_UPLOAD_TOKEN_LEN,
                        "Ignoring invalid RIDGE_RELEASE_UPLOAD_TOKEN (must be >= 32 printable non-whitespace chars)"
                    );
                    None
                } else {
                    Some(token)
                }
            });

        Self {
            storage_dir,
            max_upload_bytes: max_upload_mb * 1024 * 1024,
            upload_token,
        }
    }

    pub fn max_upload_mb(&self) -> usize {
        self.max_upload_bytes / (1024 * 1024)
    }
}
