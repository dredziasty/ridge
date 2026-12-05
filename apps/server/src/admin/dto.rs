use crate::storage::StorageBucketStats;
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
pub struct PhotoStorageBucketDto {
    pub files: u64,
    pub bytes: u64,
}

impl From<StorageBucketStats> for PhotoStorageBucketDto {
    fn from(bucket: StorageBucketStats) -> Self {
        Self {
            files: bucket.files,
            bytes: bucket.bytes,
        }
    }
}

#[derive(Serialize)]
pub struct PhotoStorageStatsDto {
    pub storage_dir: String,
    pub dir_exists: bool,
    pub store_original: bool,
    pub total_bytes: u64,
    pub total_files: u64,
    pub route_dirs: u64,
    pub originals: PhotoStorageBucketDto,
    pub display: PhotoStorageBucketDto,
    pub thumbnails: PhotoStorageBucketDto,
    pub temp: PhotoStorageBucketDto,
    pub other: PhotoStorageBucketDto,
    pub total_photos: i64,
    pub routes_with_photos: i64,
    pub ready_photos: i64,
    pub pending_photos: i64,
    pub processing_photos: i64,
    pub failed_photos: i64,
    pub originals_in_db: i64,
    pub tracked_files: i64,
    pub tracked_bytes: i64,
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
