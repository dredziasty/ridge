use super::{
    entity::{DeletedPhotoKeysRow, ProcessingPhotoRow, RoutePhotoRow},
    queries::find_by_id,
};
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct InsertPhotoParams<'a> {
    pub id: Uuid,
    pub route_id: Uuid,
    pub uploaded_by: Uuid,
    pub original_key: &'a str,
    pub original_mime: &'a str,
    pub original_size_bytes: i64,
    pub original_filename: &'a str,
    pub width: i32,
    pub height: i32,
    pub taken_at: Option<DateTime<Utc>>,
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub location_source: &'a str,
}

pub struct UpdatePhotoParams<'a> {
    pub id: Uuid,
    pub route_id: Uuid,
    pub update_location: bool,
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub location_source: Option<&'a str>,
    pub update_taken_at: bool,
    pub taken_at: Option<DateTime<Utc>>,
}

pub struct MarkReadyParams<'a> {
    pub id: Uuid,
    pub route_id: Uuid,
    pub storage_key: &'a str,
    pub thumb_key: &'a str,
    pub width: i32,
    pub height: i32,
    pub size_bytes: i64,
    pub thumb_size_bytes: i64,
    pub keep_original: bool,
}

pub async fn insert_pending(
    db: &PgPool,
    params: InsertPhotoParams<'_>,
) -> Result<RoutePhotoRow, sqlx::Error> {
    sqlx::query(
        "INSERT INTO route_photos (
             id, route_id, uploaded_by, storage_key, thumb_key, original_key,
             original_mime, original_size_bytes, original_filename, status,
             width, height, size_bytes, thumb_size_bytes, taken_at,
             location, location_source
         )
         VALUES (
             $1, $2, $3, '', '', $4,
             $5, $6, $7, 'pending',
             $8, $9, 0, 0, $10,
             CASE WHEN $11 IS NOT NULL AND $12 IS NOT NULL
                  THEN ST_SetSRID(ST_MakePoint($11, $12), 4326)
                  ELSE NULL END,
             $13
         )",
    )
    .bind(params.id)
    .bind(params.route_id)
    .bind(params.uploaded_by)
    .bind(params.original_key)
    .bind(params.original_mime)
    .bind(params.original_size_bytes)
    .bind(params.original_filename)
    .bind(params.width)
    .bind(params.height)
    .bind(params.taken_at)
    .bind(params.lon)
    .bind(params.lat)
    .bind(params.location_source)
    .execute(db)
    .await?;

    find_by_id(db, params.route_id, params.id)
        .await?
        .ok_or(sqlx::Error::RowNotFound)
}

pub async fn set_job_id(db: &PgPool, photo_id: Uuid, job_id: Uuid) -> Result<(), sqlx::Error> {
    sqlx::query("UPDATE route_photos SET job_id = $2 WHERE id = $1")
        .bind(photo_id)
        .bind(job_id)
        .execute(db)
        .await?;
    Ok(())
}

pub async fn mark_processing(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
) -> Result<Option<ProcessingPhotoRow>, sqlx::Error> {
    sqlx::query_as::<_, ProcessingPhotoRow>(
        "UPDATE route_photos
         SET status = 'processing',
             processing_error = NULL,
             updated_at = NOW()
         WHERE route_id = $1 AND id = $2
         RETURNING original_key",
    )
    .bind(route_id)
    .bind(photo_id)
    .fetch_optional(db)
    .await
}

pub async fn mark_ready(
    db: &PgPool,
    params: MarkReadyParams<'_>,
) -> Result<Option<RoutePhotoRow>, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE route_photos
         SET status = 'ready',
             processing_error = NULL,
             storage_key = $3,
             thumb_key = $4,
             width = $5,
             height = $6,
             size_bytes = $7,
             thumb_size_bytes = $8,
             original_key = CASE WHEN $9 THEN original_key ELSE NULL END,
             original_size_bytes = CASE WHEN $9 THEN original_size_bytes ELSE 0 END,
             updated_at = NOW()
         WHERE route_id = $1 AND id = $2",
    )
    .bind(params.route_id)
    .bind(params.id)
    .bind(params.storage_key)
    .bind(params.thumb_key)
    .bind(params.width)
    .bind(params.height)
    .bind(params.size_bytes)
    .bind(params.thumb_size_bytes)
    .bind(params.keep_original)
    .execute(db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Ok(None);
    }

    find_by_id(db, params.route_id, params.id).await
}

pub async fn mark_failed(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
    error: &str,
) -> Result<bool, sqlx::Error> {
    let res = sqlx::query(
        "UPDATE route_photos
         SET status = 'failed',
             processing_error = $3,
             updated_at = NOW()
         WHERE route_id = $1 AND id = $2",
    )
    .bind(route_id)
    .bind(photo_id)
    .bind(error)
    .execute(db)
    .await?;
    Ok(res.rows_affected() > 0)
}

pub async fn update(
    db: &PgPool,
    params: UpdatePhotoParams<'_>,
) -> Result<Option<RoutePhotoRow>, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE route_photos
         SET location = CASE
                 WHEN $3 THEN
                     CASE WHEN $4 IS NOT NULL AND $5 IS NOT NULL
                          THEN ST_SetSRID(ST_MakePoint($4, $5), 4326)
                          ELSE NULL END
                 ELSE location
             END,
             location_source = CASE
                 WHEN $3 THEN COALESCE($6, 'none')
                 ELSE location_source
             END,
             taken_at = CASE WHEN $7 THEN $8 ELSE taken_at END,
             updated_at = NOW()
         WHERE id = $1 AND route_id = $2",
    )
    .bind(params.id)
    .bind(params.route_id)
    .bind(params.update_location)
    .bind(params.lon)
    .bind(params.lat)
    .bind(params.location_source)
    .bind(params.update_taken_at)
    .bind(params.taken_at)
    .execute(db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Ok(None);
    }

    find_by_id(db, params.route_id, params.id).await
}

pub async fn update_matched_location(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
    lon: f64,
    lat: f64,
) -> Result<bool, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE route_photos
         SET location = ST_SetSRID(ST_MakePoint($3, $4), 4326),
             location_source = 'gpx_time',
             updated_at = NOW()
         WHERE route_id = $1 AND id = $2",
    )
    .bind(route_id)
    .bind(photo_id)
    .bind(lon)
    .bind(lat)
    .execute(db)
    .await?
    .rows_affected();

    Ok(affected > 0)
}

pub async fn delete(
    db: &PgPool,
    route_id: Uuid,
    photo_id: Uuid,
) -> Result<Option<DeletedPhotoKeysRow>, sqlx::Error> {
    sqlx::query_as::<_, DeletedPhotoKeysRow>(
        "DELETE FROM route_photos
         WHERE route_id = $1 AND id = $2
         RETURNING storage_key, thumb_key, original_key",
    )
    .bind(route_id)
    .bind(photo_id)
    .fetch_optional(db)
    .await
}
