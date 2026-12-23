use crate::{
    routes::{EphemeralTerrain, export_dto::RoutePlacesResponse},
    routing::dto::DemSourceDto,
};
use base64::{Engine as _, engine::general_purpose::STANDARD};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize)]
pub struct DemoBoundsDto {
    pub max_routing_distance_km: f64,
    pub max_terrain_span_km: f64,
    pub max_terrain_points: usize,
    pub max_terrain_grid: usize,
    pub max_terrain_body_bytes: usize,
}

#[derive(Debug, Clone, Serialize)]
pub struct DemoConfigDto {
    pub enabled: bool,
    pub turnstile_site_key: Option<String>,
    pub session_ttl_secs: u64,
    pub bounds: DemoBoundsDto,
}

#[derive(Debug, Deserialize)]
pub struct DemoSessionRequestDto {
    #[serde(alias = "token")]
    pub turnstile_token: String,
}

#[derive(Debug, Serialize)]
pub struct DemoSessionResponseDto {
    pub expires_at: i64,
    pub expires_in_secs: u64,
}

#[derive(Debug, Clone, Copy, Deserialize)]
pub struct DemoRoutingQueryDto {
    pub lon1: f32,
    pub lat1: f32,
    pub lon2: f32,
    pub lat2: f32,
}

#[derive(Debug, Deserialize)]
pub struct DemoTerrainRequestDto {
    pub coordinates: Vec<[f32; 2]>,
    #[serde(default = "default_margin_pct")]
    pub margin_pct: f64,
    #[serde(default)]
    pub rotation_deg: f64,
    #[serde(default)]
    pub offset_x_pct: f64,
    #[serde(default)]
    pub offset_y_pct: f64,
    #[serde(default)]
    pub square_crop: bool,
    #[serde(default = "default_max_grid")]
    pub max_grid: usize,
    #[serde(default = "default_places_limit")]
    pub places_limit: usize,
}

#[derive(Debug, Serialize)]
pub struct DemoTerrainResponseDto {
    pub dem_base64: String,
    pub dem_source: DemSourceDto,
    pub places: RoutePlacesResponse,
}

impl From<EphemeralTerrain> for DemoTerrainResponseDto {
    fn from(terrain: EphemeralTerrain) -> Self {
        Self {
            dem_base64: STANDARD.encode(&terrain.dem_bytes),
            dem_source: DemSourceDto::from(terrain.dem_source),
            places: terrain.places,
        }
    }
}

fn default_margin_pct() -> f64 {
    15.0
}

fn default_max_grid() -> usize {
    220
}

fn default_places_limit() -> usize {
    15
}
