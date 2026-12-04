use serde::{Deserialize, Serialize};

fn default_limit() -> i64 {
    8
}

fn default_along_radius_m() -> f64 {
    100.0
}

fn default_along_limit() -> usize {
    16
}

#[derive(Deserialize)]
pub struct RecordRecentPlacePayload {
    pub id: String,
    pub name: String,
    #[serde(default)]
    pub alt_name: Option<String>,
    pub kind: String,
    #[serde(default)]
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
}

#[derive(Deserialize)]
pub struct SearchQuery {
    #[serde(default)]
    pub q: String,
    #[serde(default = "default_limit")]
    pub limit: i64,
}

#[derive(Serialize)]
pub struct PlaceDto {
    pub id: String,
    pub name: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub alt_name: Option<String>,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
}

#[derive(Serialize)]
pub struct PlaceSearchResponse {
    pub items: Vec<PlaceDto>,
    pub indexed: bool,
}

#[derive(Deserialize)]
pub struct AlongRoutePayload {
    pub coordinates: Vec<[f32; 2]>,
    #[serde(default = "default_along_radius_m")]
    pub radius_m: f64,
    #[serde(default = "default_along_limit")]
    pub limit: usize,
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteProfilePlaceDto {
    pub id: String,
    pub name: String,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
    pub route_distance_m: f64,
    pub distance_to_route_m: f64,
    pub importance: i16,
    pub priority_rank: usize,
}

#[derive(Debug, Clone, Serialize)]
pub struct AlongRoutePlacesResponse {
    pub items: Vec<RouteProfilePlaceDto>,
    pub indexed: bool,
}
