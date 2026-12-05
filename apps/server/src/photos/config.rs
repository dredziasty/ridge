use std::path::PathBuf;

#[derive(Debug, Clone)]
pub struct PhotoConfig {
    pub storage_dir: PathBuf,
    pub max_upload_bytes: usize,
    pub max_dim: u32,
    pub thumb_dim: u32,
    pub webp_quality: f32,
    pub thumb_quality: f32,
    pub max_concurrent_process: usize,
    pub store_original: bool,
}

impl Default for PhotoConfig {
    fn default() -> Self {
        Self {
            storage_dir: PathBuf::from("data/photos"),
            max_upload_bytes: 25 * 1024 * 1024,
            max_dim: 2048,
            thumb_dim: 400,
            webp_quality: 80.0,
            thumb_quality: 75.0,
            max_concurrent_process: 3,
            store_original: true,
        }
    }
}

impl PhotoConfig {
    pub fn from_env() -> Self {
        let storage_dir = std::env::var("RIDGE_PHOTOS_DIR")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("data/photos"));

        let max_upload_mb = parse_usize_env("RIDGE_PHOTO_MAX_UPLOAD_MB", 25).clamp(5, 80);
        let max_dim = parse_u32_env("RIDGE_PHOTO_MAX_DIM", 2048).clamp(800, 4096);
        let thumb_dim = parse_u32_env("RIDGE_PHOTO_THUMB_DIM", 400).clamp(160, 800);
        let webp_quality = parse_f32_env("RIDGE_PHOTO_WEBP_QUALITY", 80.0).clamp(50.0, 95.0);
        let thumb_quality = parse_f32_env("RIDGE_PHOTO_THUMB_QUALITY", 75.0).clamp(45.0, 90.0);
        let max_concurrent_process =
            parse_usize_env("RIDGE_PHOTO_MAX_CONCURRENT_PROCESS", 3).clamp(1, 16);
        let store_original = parse_bool_env("RIDGE_PHOTO_STORE_ORIGINAL", true);

        Self {
            storage_dir,
            max_upload_bytes: max_upload_mb * 1024 * 1024,
            max_dim,
            thumb_dim,
            webp_quality,
            thumb_quality,
            max_concurrent_process,
            store_original,
        }
    }
}

fn parse_usize_env(key: &str, default: usize) -> usize {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<usize>().ok())
        .unwrap_or(default)
}

fn parse_u32_env(key: &str, default: u32) -> u32 {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<u32>().ok())
        .unwrap_or(default)
}

fn parse_f32_env(key: &str, default: f32) -> f32 {
    std::env::var(key)
        .ok()
        .and_then(|v| v.trim().parse::<f32>().ok())
        .filter(|v| v.is_finite())
        .unwrap_or(default)
}

fn parse_bool_env(key: &str, default: bool) -> bool {
    match std::env::var(key).ok().as_deref().map(str::trim) {
        Some("1" | "true" | "TRUE" | "yes" | "YES") => true,
        Some("0" | "false" | "FALSE" | "no" | "NO") => false,
        _ => default,
    }
}
