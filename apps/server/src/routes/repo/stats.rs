use super::{entity::RouteSummaryRow, queries::find_summary_by_id_for_user};
use chrono::NaiveDate;
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

#[derive(Debug, Clone, FromRow)]
pub struct RouteStatRow {
    pub id: Uuid,
    pub name: String,
    pub distance_m: f64,
    pub ascent_m: Option<f64>,
    pub descent_m: f64,
    pub max_elevation_m: Option<f64>,
    pub tags: Vec<String>,
    pub trip_date: Option<NaiveDate>,
    pub access_role: String,
    pub exclude_from_stats: bool,
}

pub async fn find_user_route_stats(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<RouteStatRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteStatRow>(
        "SELECT
             r.id,
             r.name,
             r.distance_m,
             r.ascent_m,
             r.descent_m,
             CASE
                 WHEN rse.route_id IS NULL
                      AND r.elevation_profile IS NOT NULL
                      AND jsonb_typeof(r.elevation_profile) = 'array'
                 THEN (
                     SELECT MAX((elem->>'elevation_m')::double precision)
                     FROM jsonb_array_elements(r.elevation_profile) AS elem
                     WHERE elem ? 'elevation_m'
                 )
                 ELSE NULL
             END AS max_elevation_m,
             r.tags,
             r.trip_date,
             CASE WHEN r.user_id = $1 THEN 'owner' ELSE rs.permission END AS access_role,
             (rse.route_id IS NOT NULL) AS exclude_from_stats
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         LEFT JOIN route_stats_exclusions rse ON rse.route_id = r.id AND rse.user_id = $1
         WHERE r.user_id = $1 OR rs.user_id IS NOT NULL
         ORDER BY r.trip_date DESC NULLS LAST, r.id DESC",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn set_route_stats_exclusion(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
    exclude: bool,
) -> Result<Option<RouteSummaryRow>, sqlx::Error> {
    if exclude {
        sqlx::query(
            "INSERT INTO route_stats_exclusions (route_id, user_id)
             VALUES ($1, $2)
             ON CONFLICT (route_id, user_id) DO NOTHING",
        )
        .bind(route_id)
        .bind(user_id)
        .execute(db)
        .await?;
    } else {
        sqlx::query(
            "DELETE FROM route_stats_exclusions
             WHERE route_id = $1 AND user_id = $2",
        )
        .bind(route_id)
        .bind(user_id)
        .execute(db)
        .await?;
    }

    find_summary_by_id_for_user(db, route_id, user_id).await
}
