use serde::{Deserialize, Serialize};

#[derive(Debug, Deserialize, Default)]
#[serde(default)]
pub struct RouteStatsQuery {
    pub scope: Option<String>,
    pub year: Option<i32>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct SetRouteStatsExclusionPayload {
    pub exclude_from_stats: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct StatsTotalsDto {
    pub trip_count: i64,
    pub owned_count: i64,
    pub shared_count: i64,
    pub total_distance_km: f64,
    pub avg_distance_km: f64,
    pub total_ascent_m: f64,
    pub avg_ascent_m: Option<f64>,
    pub total_descent_m: f64,
    pub total_got_points: i64,
    pub total_estimated_minutes: i64,
}

#[derive(Debug, Clone, Serialize)]
pub struct TimelineBucketDto {
    pub key: String,
    pub label: String,
    pub trip_count: i64,
    pub distance_km: f64,
    pub ascent_m: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteRecordDto {
    pub route_id: String,
    pub route_name: String,
    pub trip_date: Option<String>,
    pub value: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteRecordsDto {
    pub longest_distance: Option<RouteRecordDto>,
    pub biggest_ascent: Option<RouteRecordDto>,
    pub highest_elevation: Option<RouteRecordDto>,
    pub steepest_climb: Option<RouteRecordDto>,
}

#[derive(Debug, Clone, Serialize)]
pub struct TagStatDto {
    pub tag: String,
    pub trip_count: i64,
    pub distance_km: f64,
    pub ascent_m: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct RouteStatsResponseDto {
    pub scope: String,
    pub year: Option<i32>,
    pub has_shared_routes: bool,
    pub available_years: Vec<i32>,
    pub undated_count: i64,
    pub totals: StatsTotalsDto,
    pub timeline_granularity: String,
    pub timeline: Vec<TimelineBucketDto>,
    pub records: RouteRecordsDto,
    pub tags: Vec<TagStatDto>,
}
