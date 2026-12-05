use super::entity::{PhotoStatsSummaryRow, RoutePhotoBlobRow, RoutePhotoCountRow, RoutePhotoRow};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn list_by_route(db: &PgPool, route_id: Uuid) -> Result<Vec<RoutePhotoRow>, sqlx::Error> {
    sqlx::query_as::<_, RoutePhotoRow>(
        "SELECT
             p.id,
             p.route_id,
             p.uploaded_by,
             COALESCE(NULLIF(u.display_name, ''), u.username, '') AS uploader_display_name,
             p.original_filename,
             p.original_mime,
             p.original_size_bytes,
             (p.original_key IS NOT NULL) AS has_original,
             p.status,
             p.processing_error,
             p.width,
             p.height,
             p.size_bytes,
             p.taken_at,
             ST_X(p.location)::double precision AS lon,
             ST_Y(p.location)::double precision AS lat,
             p.location_source,
             p.created_at
         FROM route_photos p
         LEFT JOIN users u ON u.id = p.uploaded_by
         WHERE p.route_id = $1
         ORDER BY COALESCE(p.taken_at, p.created_at) ASC, p.created_at ASC",
    )
    .bind(route_id)
    .fetch_all(db)
    .await
}

pub async fn find_by_id(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
) -> Result<Option<RoutePhotoRow>, sqlx::Error> {
    sqlx::query_as::<_, RoutePhotoRow>(
        "SELECT
             p.id,
             p.route_id,
             p.uploaded_by,
             COALESCE(NULLIF(u.display_name, ''), u.username, '') AS uploader_display_name,
             p.original_filename,
             p.original_mime,
             p.original_size_bytes,
             (p.original_key IS NOT NULL) AS has_original,
             p.status,
             p.processing_error,
             p.width,
             p.height,
             p.size_bytes,
             p.taken_at,
             ST_X(p.location)::double precision AS lon,
             ST_Y(p.location)::double precision AS lat,
             p.location_source,
             p.created_at
         FROM route_photos p
         LEFT JOIN users u ON u.id = p.uploaded_by
         WHERE p.route_id = $1 AND p.id = $2",
    )
    .bind(route_id)
    .bind(photo_id)
    .fetch_optional(db)
    .await
}

pub async fn find_blob_by_id(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
) -> Result<Option<RoutePhotoBlobRow>, sqlx::Error> {
    sqlx::query_as::<_, RoutePhotoBlobRow>(
        "SELECT id, status, storage_key, thumb_key, original_key, original_mime, original_filename
         FROM route_photos
         WHERE route_id = $1 AND id = $2",
    )
    .bind(route_id)
    .bind(photo_id)
    .fetch_optional(db)
    .await
}

pub async fn count_by_route_ids(
    db: &PgPool,
    route_ids: &[Uuid],
) -> Result<Vec<RoutePhotoCountRow>, sqlx::Error> {
    if route_ids.is_empty() {
        return Ok(Vec::new());
    }
    sqlx::query_as::<_, RoutePhotoCountRow>(
        "SELECT route_id, COUNT(*)::bigint AS count
         FROM route_photos
         WHERE route_id = ANY($1)
         GROUP BY route_id",
    )
    .bind(route_ids)
    .fetch_all(db)
    .await
}

pub async fn fetch_stats_summary(db: &PgPool) -> Result<PhotoStatsSummaryRow, sqlx::Error> {
    sqlx::query_as::<_, PhotoStatsSummaryRow>(
        "SELECT
             COUNT(*)::bigint AS total_photos,
             COUNT(DISTINCT route_id)::bigint AS routes_with_photos,
             COUNT(*) FILTER (WHERE status = 'ready')::bigint AS ready_photos,
             COUNT(*) FILTER (WHERE status = 'pending')::bigint AS pending_photos,
             COUNT(*) FILTER (WHERE status = 'processing')::bigint AS processing_photos,
             COUNT(*) FILTER (WHERE status = 'failed')::bigint AS failed_photos,
             COUNT(*) FILTER (WHERE original_key IS NOT NULL)::bigint AS originals_count,
             (
                 COUNT(*) FILTER (WHERE storage_key <> '')
                 + COUNT(*) FILTER (WHERE thumb_key <> '')
                 + COUNT(*) FILTER (WHERE original_key IS NOT NULL)
             )::bigint AS tracked_files,
             COALESCE(
                 SUM(
                     size_bytes
                     + thumb_size_bytes
                     + CASE WHEN original_key IS NOT NULL THEN original_size_bytes ELSE 0 END
                 ),
                 0
             )::bigint AS tracked_bytes
         FROM route_photos",
    )
    .fetch_one(db)
    .await
}
