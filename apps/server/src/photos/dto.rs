use super::repo::{RoutePhotoCountRow, RoutePhotoRow};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize)]
pub struct RoutePhotoDto {
    pub id: String,
    pub route_id: String,
    pub uploaded_by: Option<String>,
    pub uploader_display_name: String,
    pub original_filename: String,
    pub status: String,
    pub processing_error: Option<String>,
    pub width: i32,
    pub height: i32,
    pub size_bytes: i64,
    pub taken_at: Option<String>,
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub location_source: String,
    pub url: Option<String>,
    pub thumb_url: Option<String>,
    pub original_url: Option<String>,
    pub original_size_bytes: Option<i64>,
    pub original_mime: Option<String>,
    pub created_at: String,
}

impl From<RoutePhotoRow> for RoutePhotoDto {
    fn from(row: RoutePhotoRow) -> Self {
        let id = row.id.to_string();
        let route_id = row.route_id.to_string();
        let is_ready = row.status == "ready";
        let url = is_ready.then(|| format!("/routes/{route_id}/photos/{id}/file"));
        let thumb_url = is_ready.then(|| format!("/routes/{route_id}/photos/{id}/thumb"));
        let original_url = row
            .has_original
            .then(|| format!("/routes/{route_id}/photos/{id}/original"));
        let original_size_bytes = row.has_original.then_some(row.original_size_bytes);
        let original_mime = row.has_original.then_some(row.original_mime);

        Self {
            id,
            route_id,
            uploaded_by: row.uploaded_by.map(|u| u.to_string()),
            uploader_display_name: row.uploader_display_name,
            original_filename: row.original_filename,
            status: row.status,
            processing_error: row.processing_error,
            width: row.width,
            height: row.height,
            size_bytes: row.size_bytes,
            taken_at: row.taken_at.map(|dt| dt.to_rfc3339()),
            lon: row.lon,
            lat: row.lat,
            location_source: row.location_source,
            url,
            thumb_url,
            original_url,
            original_size_bytes,
            original_mime,
            created_at: row.created_at.to_rfc3339(),
        }
    }
}

#[derive(Debug, Default, Deserialize)]
#[serde(default)]
pub struct UpdateRoutePhotoPayload {
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub clear_location: bool,
    pub taken_at: Option<Option<String>>,
}

#[derive(Debug, Default, Deserialize)]
#[serde(default)]
pub struct MatchRoutePhotosPayload {
    pub time_offset_secs: Option<i64>,
    pub overwrite_gpx_matches: bool,
}

#[derive(Debug, Serialize)]
pub struct MatchRoutePhotosResultDto {
    pub matched_count: usize,
    pub photos: Vec<RoutePhotoDto>,
}

#[derive(Debug, Serialize)]
pub struct RoutePhotoCountDto {
    pub route_id: String,
    pub count: i64,
}

impl From<RoutePhotoCountRow> for RoutePhotoCountDto {
    fn from(row: RoutePhotoCountRow) -> Self {
        Self {
            route_id: row.route_id.to_string(),
            count: row.count,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotoCreatedEventDto {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub photo: RoutePhotoDto,
}

impl PhotoCreatedEventDto {
    pub fn new(route_id: String, photo: RoutePhotoDto) -> Self {
        Self {
            event_type: "photo_created",
            route_id,
            photo,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotoUpdatedEventDto {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub photo: RoutePhotoDto,
}

impl PhotoUpdatedEventDto {
    pub fn new(route_id: String, photo: RoutePhotoDto) -> Self {
        Self {
            event_type: "photo_updated",
            route_id,
            photo,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotoReadyEventDto {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub photo: RoutePhotoDto,
}

impl PhotoReadyEventDto {
    pub fn new(route_id: String, photo: RoutePhotoDto) -> Self {
        Self {
            event_type: "photo_ready",
            route_id,
            photo,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct PhotoFailedEventDto {
    #[serde(rename = "type")]
    pub event_type: &'static str,
    pub route_id: String,
    pub photo_id: String,
    pub error: String,
}

impl PhotoFailedEventDto {
    pub fn new(route_id: String, photo_id: String, error: String) -> Self {
        Self {
            event_type: "photo_failed",
            route_id,
            photo_id,
            error,
        }
    }
}
