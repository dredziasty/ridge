use crate::photos::{error::PhotoError, repo};
use sqlx::PgPool;

#[derive(Debug, Clone, Default)]
pub struct PhotoStorageSummary {
    pub total_photos: i64,
    pub routes_with_photos: i64,
    pub ready_photos: i64,
    pub pending_photos: i64,
    pub processing_photos: i64,
    pub failed_photos: i64,
    pub originals_count: i64,
    pub tracked_files: i64,
    pub tracked_bytes: i64,
}

pub async fn get_photo_storage_summary(db: &PgPool) -> Result<PhotoStorageSummary, PhotoError> {
    let row = repo::fetch_stats_summary(db).await?;
    Ok(PhotoStorageSummary {
        total_photos: row.total_photos,
        routes_with_photos: row.routes_with_photos,
        ready_photos: row.ready_photos,
        pending_photos: row.pending_photos,
        processing_photos: row.processing_photos,
        failed_photos: row.failed_photos,
        originals_count: row.originals_count,
        tracked_files: row.tracked_files,
        tracked_bytes: row.tracked_bytes,
    })
}
