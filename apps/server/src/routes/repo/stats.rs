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
                 WHEN r.elevation_profile IS NOT NULL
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
             CASE WHEN r.user_id = $1 THEN 'owner' ELSE rs.permission END AS access_role
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         WHERE r.user_id = $1 OR rs.user_id IS NOT NULL
         ORDER BY r.trip_date DESC NULLS LAST, r.id DESC",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}
