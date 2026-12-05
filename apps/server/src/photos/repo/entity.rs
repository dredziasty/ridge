use chrono::{DateTime, Utc};
use sqlx::FromRow;
use uuid::Uuid;

#[derive(FromRow)]
pub struct RoutePhotoRow {
    pub id: Uuid,
    pub route_id: Uuid,
    pub uploaded_by: Option<Uuid>,
    pub uploader_display_name: String,
    pub original_filename: String,
    pub original_mime: String,
    pub original_size_bytes: i64,
    pub has_original: bool,
    pub status: String,
    pub processing_error: Option<String>,
    pub width: i32,
    pub height: i32,
    pub size_bytes: i64,
    pub taken_at: Option<DateTime<Utc>>,
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub location_source: String,
    pub created_at: DateTime<Utc>,
}

#[derive(FromRow)]
pub struct RoutePhotoBlobRow {
    pub id: Uuid,
    pub status: String,
    pub storage_key: String,
    pub thumb_key: String,
    pub original_key: Option<String>,
    pub original_mime: String,
    pub original_filename: String,
}

#[derive(FromRow)]
pub struct ProcessingPhotoRow {
    pub original_key: Option<String>,
}

#[derive(FromRow)]
pub struct DeletedPhotoKeysRow {
    pub storage_key: String,
    pub thumb_key: String,
    pub original_key: Option<String>,
}

#[derive(FromRow)]
pub struct RoutePhotoCountRow {
    pub route_id: Uuid,
    pub count: i64,
}
