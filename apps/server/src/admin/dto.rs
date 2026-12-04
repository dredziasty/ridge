use serde::{Deserialize, Serialize};

#[derive(Serialize)]
pub struct DbTableStat {
    pub name: String,
    pub total_bytes: i64,
    pub table_bytes: i64,
    pub index_bytes: i64,
    pub row_estimate: i64,
}

#[derive(Serialize)]
pub struct DbStatsDto {
    pub database_name: String,
    pub total_bytes: i64,
    pub tables_bytes: i64,
    pub indexes_bytes: i64,
    pub total_rows_estimate: i64,
    pub tables: Vec<DbTableStat>,
}

#[derive(Serialize)]
pub struct AdminUserDto {
    pub id: String,
    pub username: String,
    pub display_name: String,
    pub role: String,
    pub is_active: bool,
    pub route_count: i64,
    pub active_sessions: i64,
    pub created_at: String,
    pub last_login_at: Option<String>,
}

#[derive(Deserialize)]
pub struct UpdateAdminUserPayload {
    pub is_active: bool,
}
