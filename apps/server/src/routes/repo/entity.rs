use chrono::{DateTime, NaiveDate, Utc};
use ridge_core::routes::ElevationSample;
use serde_json::Value;
use sqlx::{FromRow, types::Json as SqlxJson};
use uuid::Uuid;

#[derive(FromRow)]
pub struct RouteSummaryRow {
    pub id: Uuid,
    pub name: String,
    pub distance_m: f64,
    pub ascent_m: Option<f64>,
    pub tags: Vec<String>,
    pub planned_for_print: bool,
    pub exclude_from_stats: bool,
    pub print_count: i64,
    pub thumbnail_path: Option<String>,
    pub trip_date: Option<NaiveDate>,
    pub created_at: DateTime<Utc>,
    pub access_role: String,
    pub owner_username: String,
    pub owner_display_name: String,
    pub shared_with_count: i64,
}

#[derive(FromRow)]
pub struct RouteGeometryRow {
    pub id: Uuid,
    pub name: String,
    pub distance_m: f64,
    pub ascent_m: Option<f64>,
    pub tags: Vec<String>,
    pub planned_for_print: bool,
    pub print_count: i64,
    pub geojson: SqlxJson<Value>,
    pub access_role: String,
}

#[derive(FromRow)]
pub struct RouteRow {
    pub id: Uuid,
    pub name: String,
    pub distance_m: f64,
    pub descent_m: f64,
    pub geojson: SqlxJson<Value>,
    pub created_at: DateTime<Utc>,
    pub ascent_m: Option<f64>,
    pub elevation_profile: Option<SqlxJson<Vec<ElevationSample>>>,
    pub studio_config: Option<SqlxJson<Value>>,
    pub tags: Vec<String>,
    pub planned_for_print: bool,
    pub exclude_from_stats: bool,
    pub print_count: i64,
    pub thumbnail_path: Option<String>,
    pub trip_date: Option<NaiveDate>,
    pub access_role: String,
    pub owner_username: String,
    pub owner_display_name: String,
    pub shared_with_count: i64,
}

#[derive(FromRow)]
pub struct MissingThumbnailRow {
    pub id: Uuid,
    pub geojson: SqlxJson<Value>,
}

#[derive(FromRow)]
pub struct InsertedRouteRow {
    pub id: Uuid,
    pub created_at: DateTime<Utc>,
}

#[derive(FromRow)]
pub struct RoutePrintRow {
    pub id: Uuid,
    pub route_id: Uuid,
    pub label: String,
    pub mode: String,
    pub preset_name: Option<String>,
    pub dimensions_mm: Option<String>,
    pub notes: String,
    pub studio_config: Option<SqlxJson<Value>>,
    pub printed_at: DateTime<Utc>,
}

#[derive(FromRow)]
pub struct RouteShareRow {
    pub user_id: Uuid,
    pub username: String,
    pub display_name: String,
    pub permission: String,
    pub created_at: DateTime<Utc>,
}
