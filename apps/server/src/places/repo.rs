use sqlx::{FromRow, PgPool};
use uuid::Uuid;

#[derive(FromRow)]
pub struct RecentPlaceRow {
    pub place_id: String,
    pub name: String,
    pub alt_name: Option<String>,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
}

#[derive(FromRow)]
pub struct PlaceRow {
    pub id: Uuid,
    pub name: String,
    pub alt_name: Option<String>,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
}

#[derive(FromRow)]
pub struct PlaceCandidateRow {
    pub id: Uuid,
    pub name: String,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
    pub importance: i16,
}

pub struct UpsertRecentPlaceParams<'a> {
    pub user_id: Uuid,
    pub place_id: &'a str,
    pub name: &'a str,
    pub alt_name: Option<&'a str>,
    pub kind: &'a str,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
    pub max_recent: i64,
}

pub async fn list_recent_places(
    db: &PgPool,
    user_id: Uuid,
    limit: i64,
) -> Result<Vec<RecentPlaceRow>, sqlx::Error> {
    sqlx::query_as::<_, RecentPlaceRow>(
        "SELECT place_id, name, alt_name, kind, elevation_m, lon, lat
         FROM user_recent_place_searches
         WHERE user_id = $1
         ORDER BY searched_at DESC
         LIMIT $2",
    )
    .bind(user_id)
    .bind(limit)
    .fetch_all(db)
    .await
}

pub async fn upsert_recent_place_and_trim(
    db: &PgPool,
    params: &UpsertRecentPlaceParams<'_>,
) -> Result<(), sqlx::Error> {
    let mut tx = db.begin().await?;

    sqlx::query(
        "INSERT INTO user_recent_place_searches
             (user_id, place_id, name, alt_name, kind, elevation_m, lon, lat, searched_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW())
         ON CONFLICT (user_id, place_id) DO UPDATE
         SET name = EXCLUDED.name,
             alt_name = EXCLUDED.alt_name,
             kind = EXCLUDED.kind,
             elevation_m = EXCLUDED.elevation_m,
             lon = EXCLUDED.lon,
             lat = EXCLUDED.lat,
             searched_at = NOW()",
    )
    .bind(params.user_id)
    .bind(params.place_id)
    .bind(params.name)
    .bind(params.alt_name)
    .bind(params.kind)
    .bind(params.elevation_m)
    .bind(params.lon)
    .bind(params.lat)
    .execute(&mut *tx)
    .await?;

    sqlx::query(
        "DELETE FROM user_recent_place_searches
         WHERE user_id = $1
           AND place_id NOT IN (
               SELECT place_id
               FROM user_recent_place_searches
               WHERE user_id = $1
               ORDER BY searched_at DESC
               LIMIT $2
           )",
    )
    .bind(params.user_id)
    .bind(params.max_recent)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(())
}

pub async fn delete_recent_place(
    db: &PgPool,
    user_id: Uuid,
    place_id: &str,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "DELETE FROM user_recent_place_searches
         WHERE user_id = $1 AND place_id = $2",
    )
    .bind(user_id)
    .bind(place_id)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn clear_recent_places(db: &PgPool, user_id: Uuid) -> Result<(), sqlx::Error> {
    sqlx::query("DELETE FROM user_recent_place_searches WHERE user_id = $1")
        .bind(user_id)
        .execute(db)
        .await?;
    Ok(())
}

pub async fn has_place_aliases(db: &PgPool) -> Result<bool, sqlx::Error> {
    sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM place_aliases)")
        .fetch_one(db)
        .await
}

pub async fn has_places(db: &PgPool) -> Result<bool, sqlx::Error> {
    sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM places)")
        .fetch_one(db)
        .await
}

pub async fn search_places(
    db: &PgPool,
    normalized: &str,
    prefix_pattern: &str,
    contains_pattern: &str,
    word_start_pattern: &str,
    limit: i64,
) -> Result<Vec<PlaceRow>, sqlx::Error> {
    sqlx::query_as::<_, PlaceRow>(
        "WITH matched AS (
             SELECT
                 a.place_id,
                 MAX(
                     CASE
                         WHEN a.alias_norm = $1 THEN 2
                         WHEN a.alias_norm LIKE $2 THEN 2
                         WHEN a.alias_norm LIKE $4 THEN 2
                         WHEN a.alias_norm LIKE $3 THEN 1
                         ELSE 0
                     END
                 ) AS match_class,
                 MAX(
                     CASE
                         WHEN a.alias_norm = $1 AND a.is_primary AND a.is_polish THEN 125
                         WHEN a.alias_norm = $1 AND a.is_polish THEN 110
                         WHEN a.alias_norm = $1 THEN 90
                         WHEN a.alias_norm LIKE $2 AND a.is_primary AND a.is_polish THEN 85
                         WHEN a.alias_norm LIKE $2 AND a.is_polish THEN 75
                         WHEN a.alias_norm LIKE $2 THEN 58
                         WHEN a.alias_norm LIKE $4 AND a.is_polish THEN 60
                         WHEN a.alias_norm LIKE $4 THEN 42
                         WHEN a.alias_norm LIKE $3 AND a.is_polish THEN 35
                         WHEN a.alias_norm LIKE $3 THEN 20
                         ELSE (similarity(a.alias_norm, $1) * 40)::int
                     END
                 ) AS match_bonus,
                 MAX(similarity(a.alias_norm, $1)) AS best_sim,
                 BOOL_OR(a.is_polish) AS matched_polish
             FROM place_aliases a
             WHERE a.alias_norm LIKE $2
                OR a.alias_norm LIKE $3
                OR a.alias_norm % $1
             GROUP BY a.place_id
         )
         SELECT p.id, p.name, p.alt_name, p.kind, p.elevation_m, p.lon, p.lat
         FROM matched m
         JOIN places p ON p.id = m.place_id
         ORDER BY
             m.match_class DESC,
             (m.match_bonus + p.importance) DESC,
             p.is_polish DESC,
             m.matched_polish DESC,
             p.elevation_m DESC NULLS LAST,
             m.best_sim DESC,
             p.name ASC
         LIMIT $5",
    )
    .bind(normalized)
    .bind(prefix_pattern)
    .bind(contains_pattern)
    .bind(word_start_pattern)
    .bind(limit)
    .fetch_all(db)
    .await
}

pub async fn find_along_candidates_in_bbox(
    db: &PgPool,
    min_lon: f64,
    max_lon: f64,
    min_lat: f64,
    max_lat: f64,
) -> Result<Vec<PlaceCandidateRow>, sqlx::Error> {
    sqlx::query_as::<_, PlaceCandidateRow>(
        "SELECT id, name, kind, elevation_m, lon, lat, importance
         FROM places
         WHERE lon BETWEEN $1 AND $2
           AND lat BETWEEN $3 AND $4
           AND kind IN ('peak', 'saddle', 'hut')
         ORDER BY importance DESC, elevation_m DESC NULLS LAST, name ASC
         LIMIT 400",
    )
    .bind(min_lon)
    .bind(max_lon)
    .bind(min_lat)
    .bind(max_lat)
    .fetch_all(db)
    .await
}

pub async fn find_route_box_candidates(
    db: &PgPool,
    min_lon: f64,
    max_lon: f64,
    min_lat: f64,
    max_lat: f64,
) -> Result<Vec<PlaceCandidateRow>, sqlx::Error> {
    sqlx::query_as::<_, PlaceCandidateRow>(
        "SELECT id, name, kind, elevation_m, lon, lat, importance
         FROM places
         WHERE lon BETWEEN $1 AND $2
           AND lat BETWEEN $3 AND $4
           AND kind IN ('peak', 'hut', 'saddle')
         ORDER BY
           (kind = 'peak') DESC,
           importance DESC,
           elevation_m DESC NULLS LAST,
           name ASC
         LIMIT 150",
    )
    .bind(min_lon)
    .bind(max_lon)
    .bind(min_lat)
    .bind(max_lat)
    .fetch_all(db)
    .await
}
