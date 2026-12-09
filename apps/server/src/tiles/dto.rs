use ridge_cache::CacheStats;
use ridge_core::tiles::DEFAULT_PROVIDER_MAX_ZOOM;
use serde::{Deserialize, Serialize};

#[derive(Deserialize)]
pub struct TileQuery {
    pub url: String,
    #[serde(default)]
    pub foreground: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BasemapProvider {
    pub id: String,
    pub name: String,
    pub group: String,
    pub kind: String,
    pub url: String,
    pub tile_size: u16,
    pub max_zoom: u8,
    pub attribution: String,
    pub enabled: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateProviderDto {
    pub id: String,
    pub name: String,
    pub group: String,
    pub kind: String,
    pub url: String,
    #[serde(default = "default_tile_size")]
    pub tile_size: u16,
    #[serde(default = "default_max_zoom")]
    pub max_zoom: u8,
    #[serde(default)]
    pub attribution: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateProviderDto {
    pub name: String,
    pub group: String,
    pub kind: String,
    pub url: String,
    #[serde(default = "default_tile_size")]
    pub tile_size: u16,
    pub max_zoom: u8,
    #[serde(default)]
    pub attribution: String,
    #[serde(default)]
    pub enabled: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToggleProviderDto {
    pub enabled: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MapConfig {
    pub basemaps: Vec<BasemapProvider>,
    pub dem_url: String,
    pub hiking_overlay_url: String,
    pub mtb_overlay_url: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub trails_tiles_url: Option<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct TileCacheStatsDto {
    pub ram_entries: u64,
    pub ram_bytes: u64,
    pub disk_entries: u64,
    pub disk_bytes: u64,
}

impl From<CacheStats> for TileCacheStatsDto {
    fn from(s: CacheStats) -> Self {
        Self {
            ram_entries: s.ram_entries,
            ram_bytes: s.ram_bytes,
            disk_entries: s.disk_entries,
            disk_bytes: s.disk_bytes,
        }
    }
}

fn default_tile_size() -> u16 {
    256
}

fn default_max_zoom() -> u8 {
    DEFAULT_PROVIDER_MAX_ZOOM
}
