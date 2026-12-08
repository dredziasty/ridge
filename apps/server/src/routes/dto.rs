use ridge_core::routes::ElevationSample;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use uuid::Uuid;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(transparent)]
pub struct StudioConfigDto(pub Map<String, Value>);

impl StudioConfigDto {
    pub fn into_value(self) -> Value {
        Value::Object(self.0)
    }

    pub fn from_value(value: Value) -> Self {
        match value {
            Value::Object(map) => Self(map),
            _ => Self(Map::new()),
        }
    }
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
pub struct ElevationSampleDto {
    pub distance_m: f64,
    pub elevation_m: f64,
}

impl From<ElevationSample> for ElevationSampleDto {
    fn from(s: ElevationSample) -> Self {
        Self {
            distance_m: s.distance_m,
            elevation_m: s.elevation_m,
        }
    }
}

impl From<ElevationSampleDto> for ElevationSample {
    fn from(d: ElevationSampleDto) -> Self {
        Self {
            distance_m: d.distance_m,
            elevation_m: d.elevation_m,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RouteSummary {
    pub id: String,
    pub name: String,
    pub distance_km: f32,
    pub created_at: String,
    #[serde(default)]
    pub ascent_m: Option<f64>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub planned_for_print: bool,
    #[serde(default)]
    pub exclude_from_stats: bool,
    #[serde(default)]
    pub print_count: i64,
    #[serde(default)]
    pub thumbnail_path: Option<String>,
    #[serde(default)]
    pub trip_date: Option<String>,
    #[serde(default = "default_access_role")]
    pub access_role: String,
    #[serde(default)]
    pub owner_username: String,
    #[serde(default)]
    pub owner_display_name: String,
    #[serde(default)]
    pub shared_with_count: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SavedRoute {
    pub id: String,
    pub name: String,
    pub distance_km: f32,
    pub waypoints: Vec<[f32; 2]>,
    pub route_coords: Vec<[f32; 2]>,
    pub created_at: String,
    #[serde(default)]
    pub ascent_m: Option<f64>,
    #[serde(default)]
    pub elevation_profile: Option<Vec<ElevationSampleDto>>,
    #[serde(default)]
    pub studio_config: Option<StudioConfigDto>,
    #[serde(default)]
    pub source: Option<String>,
    #[serde(default)]
    pub track_timestamps: Option<Vec<Option<i64>>>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub planned_for_print: bool,
    #[serde(default)]
    pub exclude_from_stats: bool,
    #[serde(default)]
    pub print_count: i64,
    #[serde(default)]
    pub thumbnail_path: Option<String>,
    #[serde(default)]
    pub trip_date: Option<String>,
    #[serde(default = "default_access_role")]
    pub access_role: String,
    #[serde(default)]
    pub owner_username: String,
    #[serde(default)]
    pub owner_display_name: String,
    #[serde(default)]
    pub shared_with_count: i64,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CreateRoutePayload {
    pub name: String,
    pub distance_km: f32,
    pub waypoints: Vec<[f32; 2]>,
    pub route_coords: Vec<[f32; 2]>,
    #[serde(default)]
    pub elevation_profile: Option<Vec<ElevationSampleDto>>,
    #[serde(default)]
    pub source: Option<String>,
    #[serde(default)]
    pub track_timestamps: Option<Vec<Option<i64>>>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub planned_for_print: bool,
    #[serde(default)]
    pub trip_date: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct UpdateRouteGeometryPayload {
    pub distance_km: f32,
    pub waypoints: Vec<[f32; 2]>,
    pub route_coords: Vec<[f32; 2]>,
    #[serde(default)]
    pub elevation_profile: Option<Vec<ElevationSampleDto>>,
    #[serde(default)]
    pub source: Option<String>,
    #[serde(default)]
    pub track_timestamps: Option<Vec<Option<i64>>>,
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteGeometrySummary {
    pub id: String,
    pub name: String,
    pub distance_km: f32,
    pub ascent_m: Option<f64>,
    pub tags: Vec<String>,
    pub planned_for_print: bool,
    pub print_count: i64,
    pub coords: Vec<[f32; 2]>,
    pub access_role: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct RoutePrintEntry {
    pub id: String,
    pub route_id: String,
    pub label: String,
    pub mode: String,
    pub preset_name: Option<String>,
    pub dimensions_mm: Option<String>,
    pub notes: String,
    pub studio_config: Option<StudioConfigDto>,
    pub printed_at: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CreateRoutePrintPayload {
    pub label: String,
    #[serde(default = "default_print_mode")]
    pub mode: String,
    #[serde(default)]
    pub preset_name: Option<String>,
    #[serde(default)]
    pub dimensions_mm: Option<String>,
    #[serde(default)]
    pub notes: String,
    #[serde(default)]
    pub studio_config: Option<StudioConfigDto>,
    #[serde(default)]
    pub printed_at: Option<String>,
    #[serde(default)]
    pub clear_planned: bool,
}

#[derive(Deserialize, Default)]
#[serde(default)]
pub struct UpdateRoutePayload {
    pub name: Option<String>,
    pub tags: Option<Vec<String>>,
    pub planned_for_print: Option<bool>,
    #[serde(default, deserialize_with = "deserialize_tri_state_string")]
    pub trip_date: Option<Option<String>>,
}

fn deserialize_tri_state_string<'de, D>(deserializer: D) -> Result<Option<Option<String>>, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let raw = Option::<String>::deserialize(deserializer)?;
    let cleaned = raw
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty());
    Ok(Some(cleaned))
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteShareDto {
    pub user_id: String,
    pub username: String,
    pub display_name: String,
    pub permission: String,
    pub created_at: String,
}

#[derive(Debug, Deserialize)]
pub struct UpsertRouteSharePayload {
    pub user_id: Uuid,
    #[serde(default = "default_share_permission")]
    pub permission: String,
}

#[derive(Debug, Deserialize, Default)]
#[serde(default)]
pub struct CopyRoutePayload {
    pub name: Option<String>,
}

fn default_access_role() -> String {
    "owner".into()
}

fn default_print_mode() -> String {
    "inlay".into()
}

fn default_share_permission() -> String {
    "editor".into()
}
