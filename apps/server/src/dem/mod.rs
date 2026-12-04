//! Shared Digital Elevation Model (DEM) layer combining Polish GUGiK NMT 1 m
//! (point service + WCS GeoTIFF) with global AWS Terrarium fallback and redb caching.

pub mod blend;
pub mod crs2180;
pub mod elevation;
pub mod error;
pub mod geotiff;
pub mod gugik_nmt;
pub mod gugik_wcs;
mod repo;
pub mod terrarium;

use error::DemError;
use ridge_cache::{CachePolicy, TieredTileCache};
use ridge_core::RidgeCore;
use serde::{Deserialize, Serialize};
use sqlx::PgPool;
use std::{sync::Arc, time::Duration};
use tokio::sync::Semaphore;

pub const MIN_VALID_ELEVATION_M: f64 = -500.0;
pub const MAX_VALID_ELEVATION_M: f64 = 9_000.0;
pub const MAX_DEM_ZOOM: u8 = 13;

pub const DEFAULT_GUGIK_NMT_URL: &str = "https://services.gugik.gov.pl/nmt/";
pub const DEFAULT_GUGIK_WCS_URL: &str =
    "https://mapy.geoportal.gov.pl/wss/service/PZGIK/NMT/GRID1/WCS/DigitalTerrainModelFormatTIFF";
pub const DEFAULT_GUGIK_WCS_COVERAGE: &str = "DTM_PL-KRON86-NH_TIFF";

/// DEM data (both AWS Terrarium and GUGiK NMT) is effectively static — cache for 180 days with 30d SWR.
pub const DEM_CACHE_POLICY: CachePolicy = CachePolicy::new(
    Duration::from_secs(180 * 24 * 3600),
    Duration::from_secs(30 * 24 * 3600),
);

pub fn is_dem_url(url: &str) -> bool {
    url.starts_with("https://elevation-tiles-prod.s3.amazonaws.com/")
}

const GUGIK_MAX_CONCURRENCY: usize = 4;

/// Validates a GUGiK elevation value.
///
/// Both `services.gugik.gov.pl/nmt/` and GUGiK WCS return exact `0.0` outside Poland's
/// coverage area, so exact `0.0` (`|h| <= 1e-5`) is treated as nodata and delegated to
/// AWS Terrarium fallback (which returns ~0 m on the Baltic coast and accurate elevations
/// across borders like the Slovak Tatras or Czech Karkonosze).
pub fn is_valid_gugik_elevation(h: f64) -> bool {
    h.is_finite() && h.abs() > 1e-5 && (MIN_VALID_ELEVATION_M..=MAX_VALID_ELEVATION_M).contains(&h)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DemSourceMode {
    /// Use GUGiK NMT 1 m inside Poland with automatic fallback to AWS Terrarium.
    #[default]
    Auto,
    /// Force global AWS Terrarium (~25–30 m in Europe).
    Terrarium,
}

impl DemSourceMode {
    pub fn from_env_str(raw: &str) -> Self {
        match raw.trim().to_ascii_lowercase().as_str() {
            "terrarium" | "aws" => Self::Terrarium,
            _ => Self::Auto,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DemSourceUsed {
    Gugik,
    Hybrid,
    Terrarium,
}

impl DemSourceUsed {
    pub fn as_label(self) -> &'static str {
        match self {
            Self::Gugik => "gugik",
            Self::Hybrid => "hybrid",
            Self::Terrarium => "terrarium",
        }
    }

    /// Encodes the DEM source into bits 1..=2 of the binary `/routes/{id}/dem` header `flags` field
    /// (bit 0 is reserved for `has_water_mask`; `0` = Terrarium for backward compatibility).
    pub fn to_dem_flag_bits(self) -> u32 {
        match self {
            Self::Terrarium => 0,
            Self::Gugik => 1 << 1,
            Self::Hybrid => 2 << 1,
        }
    }
}

pub async fn find_water_geojson_in_bbox(
    db: &PgPool,
    min_lon: f64,
    min_lat: f64,
    max_lon: f64,
    max_lat: f64,
) -> Result<Option<Vec<String>>, DemError> {
    if !repo::has_water_features(db).await? {
        return Ok(None);
    }
    let rows = repo::find_water_geojson_in_bbox(db, min_lon, min_lat, max_lon, max_lat).await?;
    Ok(Some(rows.into_iter().filter_map(|r| r.geojson).collect()))
}

#[derive(Debug, Clone)]
pub struct DemConfig {
    pub default_source: DemSourceMode,
    pub gugik_nmt_url: String,
    pub gugik_wcs_url: String,
    pub gugik_wcs_coverage: String,
    pub gugik_timeout: Duration,
    pub gugik_wcs_timeout: Duration,
    pub feather_px: usize,
}

impl Default for DemConfig {
    fn default() -> Self {
        Self {
            default_source: DemSourceMode::Auto,
            gugik_nmt_url: DEFAULT_GUGIK_NMT_URL.to_string(),
            gugik_wcs_url: DEFAULT_GUGIK_WCS_URL.to_string(),
            gugik_wcs_coverage: DEFAULT_GUGIK_WCS_COVERAGE.to_string(),
            gugik_timeout: Duration::from_millis(3_500),
            gugik_wcs_timeout: Duration::from_millis(10_000),
            feather_px: 3,
        }
    }
}

impl DemConfig {
    pub fn from_env() -> Self {
        let mut cfg = Self::default();
        if let Ok(val) = std::env::var("RIDGE_DEM_SOURCE") {
            cfg.default_source = DemSourceMode::from_env_str(&val);
        }
        if let Ok(val) = std::env::var("RIDGE_GUGIK_NMT_URL") {
            let trimmed = val.trim();
            if !trimmed.is_empty() {
                cfg.gugik_nmt_url = trimmed.to_string();
            }
        }
        if let Ok(val) = std::env::var("RIDGE_GUGIK_WCS_URL") {
            let trimmed = val.trim();
            if !trimmed.is_empty() {
                cfg.gugik_wcs_url = trimmed.to_string();
            }
        }
        if let Ok(val) = std::env::var("RIDGE_GUGIK_WCS_COVERAGE") {
            let trimmed = val.trim();
            if !trimmed.is_empty() {
                cfg.gugik_wcs_coverage = trimmed.to_string();
            }
        }
        if let Ok(val) = std::env::var("RIDGE_GUGIK_TIMEOUT_MS")
            && let Ok(ms) = val.trim().parse::<u64>()
        {
            cfg.gugik_timeout = Duration::from_millis(ms.clamp(250, 30_000));
        }
        if let Ok(val) = std::env::var("RIDGE_GUGIK_WCS_TIMEOUT_MS")
            && let Ok(ms) = val.trim().parse::<u64>()
        {
            cfg.gugik_wcs_timeout = Duration::from_millis(ms.clamp(500, 60_000));
        }
        if let Ok(val) = std::env::var("RIDGE_DEM_FEATHER_PX")
            && let Ok(px) = val.trim().parse::<usize>()
        {
            cfg.feather_px = px.min(16);
        }
        cfg
    }
}

#[derive(Clone)]
pub struct DemService {
    pub core: Arc<RidgeCore>,
    pub tile_cache: Arc<TieredTileCache>,
    pub gugik_semaphore: Arc<Semaphore>,
    pub config: DemConfig,
}

impl DemService {
    pub fn new(core: Arc<RidgeCore>, tile_cache: Arc<TieredTileCache>, config: DemConfig) -> Self {
        Self {
            core,
            tile_cache,
            gugik_semaphore: Arc::new(Semaphore::new(GUGIK_MAX_CONCURRENCY)),
            config,
        }
    }

    pub fn effective_mode(&self, override_mode: Option<DemSourceMode>) -> DemSourceMode {
        override_mode.unwrap_or(self.config.default_source)
    }
}

#[cfg(test)]
#[path = "mod_tests.rs"]
mod tests;
