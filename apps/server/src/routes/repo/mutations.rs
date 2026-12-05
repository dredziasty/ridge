use super::{
    entity::{InsertedRouteRow, RouteRow, RouteSummaryRow},
    queries::{find_by_id_for_user, find_summary_by_id_for_user},
};
use chrono::NaiveDate;
use ridge_core::routes::ElevationSample;
use serde_json::Value;
use sqlx::{PgPool, types::Json as SqlxJson};
use uuid::Uuid;

pub struct InsertRouteParams<'a> {
    pub user_id: Uuid,
    pub name: &'a str,
    pub distance_m: f64,
    pub ascent_m: Option<f64>,
    pub descent_m: f64,
    pub elevation_profile: Option<&'a [ElevationSample]>,
    pub geojson: Value,
    pub studio_config: Option<&'a Value>,
    pub tags: &'a [String],
    pub planned_for_print: bool,
    pub thumbnail_path: Option<&'a str>,
    pub trip_date: Option<NaiveDate>,
}

pub struct UpdateGeometryParams<'a> {
    pub id: Uuid,
    pub user_id: Uuid,
    pub distance_m: f64,
    pub ascent_m: Option<f64>,
    pub descent_m: f64,
    pub elevation_profile: Option<&'a [ElevationSample]>,
    pub geojson: Value,
    pub thumbnail_path: Option<&'a str>,
}

pub struct UpdateMetaParams<'a> {
    pub id: Uuid,
    pub user_id: Uuid,
    pub name: Option<&'a str>,
    pub tags: Option<&'a [String]>,
    pub planned_for_print: Option<bool>,
    pub update_trip_date: bool,
    pub trip_date: Option<NaiveDate>,
}

pub async fn insert(
    db: &PgPool,
    params: InsertRouteParams<'_>,
) -> Result<InsertedRouteRow, sqlx::Error> {
    sqlx::query_as::<_, InsertedRouteRow>(
        "INSERT INTO routes (
             user_id, name, distance_m, ascent_m, descent_m, elevation_profile,
             geojson, studio_config, tags, planned_for_print, thumbnail_path, trip_date
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         RETURNING id, created_at",
    )
    .bind(params.user_id)
    .bind(params.name)
    .bind(params.distance_m)
    .bind(params.ascent_m)
    .bind(params.descent_m)
    .bind(params.elevation_profile.map(SqlxJson))
    .bind(SqlxJson(params.geojson))
    .bind(params.studio_config.map(SqlxJson))
    .bind(params.tags)
    .bind(params.planned_for_print)
    .bind(params.thumbnail_path)
    .bind(params.trip_date)
    .fetch_one(db)
    .await
}

pub async fn set_thumbnail_path(
    db: &PgPool,
    id: Uuid,
    thumbnail_path: &str,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE routes
         SET thumbnail_path = $2
         WHERE id = $1 AND thumbnail_path IS NULL",
    )
    .bind(id)
    .bind(thumbnail_path)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn update_geometry(
    db: &PgPool,
    params: UpdateGeometryParams<'_>,
) -> Result<Option<RouteRow>, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE routes
         SET distance_m = $2,
             ascent_m = $3,
             descent_m = $4,
             elevation_profile = $5,
             geojson = $6,
             thumbnail_path = $7,
             updated_at = NOW()
         WHERE id = $1",
    )
    .bind(params.id)
    .bind(params.distance_m)
    .bind(params.ascent_m)
    .bind(params.descent_m)
    .bind(params.elevation_profile.map(SqlxJson))
    .bind(SqlxJson(params.geojson))
    .bind(params.thumbnail_path)
    .execute(db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Ok(None);
    }

    find_by_id_for_user(db, params.id, params.user_id).await
}

pub async fn update_elevation(
    db: &PgPool,
    id: Uuid,
    user_id: Uuid,
    ascent_m: Option<f64>,
    descent_m: f64,
    elevation_profile: Option<&[ElevationSample]>,
) -> Result<Option<RouteRow>, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE routes
         SET ascent_m = $2,
             descent_m = $3,
             elevation_profile = $4,
             updated_at = NOW()
         WHERE id = $1",
    )
    .bind(id)
    .bind(ascent_m)
    .bind(descent_m)
    .bind(elevation_profile.map(SqlxJson))
    .execute(db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Ok(None);
    }

    find_by_id_for_user(db, id, user_id).await
}

pub async fn delete_owned(db: &PgPool, id: Uuid, owner_id: Uuid) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("DELETE FROM routes WHERE id = $1 AND user_id = $2")
        .bind(id)
        .bind(owner_id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}

pub async fn update_meta(
    db: &PgPool,
    params: UpdateMetaParams<'_>,
) -> Result<Option<RouteSummaryRow>, sqlx::Error> {
    let affected = sqlx::query(
        "UPDATE routes r
         SET name = COALESCE($2, r.name),
             tags = COALESCE($3, r.tags),
             planned_for_print = COALESCE($4, r.planned_for_print),
             trip_date = CASE WHEN $5 THEN $6 ELSE r.trip_date END,
             updated_at = NOW()
         WHERE r.id = $1",
    )
    .bind(params.id)
    .bind(params.name)
    .bind(params.tags)
    .bind(params.planned_for_print)
    .bind(params.update_trip_date)
    .bind(params.trip_date)
    .execute(db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Ok(None);
    }

    find_summary_by_id_for_user(db, params.id, params.user_id).await
}

pub async fn claim_orphan_routes(db: &PgPool, user_id: Uuid) -> Result<u64, sqlx::Error> {
    let claimed = sqlx::query("UPDATE routes SET user_id = $1 WHERE user_id IS NULL")
        .bind(user_id)
        .execute(db)
        .await?;
    Ok(claimed.rows_affected())
}
