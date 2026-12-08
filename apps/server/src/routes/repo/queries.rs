use super::entity::{MissingThumbnailRow, RouteGeometryRow, RouteRow, RouteSummaryRow};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn find_access_role(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
) -> Result<Option<String>, sqlx::Error> {
    sqlx::query_scalar(
        "SELECT
             CASE
                 WHEN r.user_id = $2 THEN 'owner'
                 ELSE rs.permission
             END AS access_role
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $2
         WHERE r.id = $1
           AND (r.user_id = $2 OR rs.user_id IS NOT NULL)",
    )
    .bind(route_id)
    .bind(user_id)
    .fetch_optional(db)
    .await
}

pub async fn find_accessible_route_ids(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<Uuid>, sqlx::Error> {
    sqlx::query_scalar(
        "SELECT r.id
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         WHERE r.user_id = $1 OR rs.user_id IS NOT NULL",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn find_route_member_ids(
    db: &PgPool,
    route_id: Uuid,
) -> Result<Vec<Uuid>, sqlx::Error> {
    sqlx::query_scalar(
        "SELECT user_id FROM routes WHERE id = $1 AND user_id IS NOT NULL
         UNION
         SELECT user_id FROM route_shares WHERE route_id = $1",
    )
    .bind(route_id)
    .fetch_all(db)
    .await
}

pub async fn find_all_for_user(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<RouteSummaryRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteSummaryRow>(
        "SELECT
             r.id,
             r.name,
             r.distance_m,
             r.ascent_m,
             r.tags,
             r.planned_for_print,
             (rse.route_id IS NOT NULL) AS exclude_from_stats,
             (SELECT COUNT(*) FROM route_prints rp WHERE rp.route_id = r.id) AS print_count,
             r.thumbnail_path,
             r.trip_date,
             r.created_at,
             CASE WHEN r.user_id = $1 THEN 'owner' ELSE rs.permission END AS access_role,
             COALESCE(o.username, '') AS owner_username,
             COALESCE(NULLIF(o.display_name, ''), o.username, '') AS owner_display_name,
             (SELECT COUNT(*) FROM route_shares s2 WHERE s2.route_id = r.id) AS shared_with_count
         FROM routes r
         LEFT JOIN users o ON o.id = r.user_id
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         LEFT JOIN route_stats_exclusions rse ON rse.route_id = r.id AND rse.user_id = $1
         WHERE r.user_id = $1 OR rs.user_id IS NOT NULL
         ORDER BY r.id DESC",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn find_summary_by_id_for_user(
    db: &PgPool,
    id: Uuid,
    user_id: Uuid,
) -> Result<Option<RouteSummaryRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteSummaryRow>(
        "SELECT
             r.id,
             r.name,
             r.distance_m,
             r.ascent_m,
             r.tags,
             r.planned_for_print,
             (rse.route_id IS NOT NULL) AS exclude_from_stats,
             (SELECT COUNT(*) FROM route_prints rp WHERE rp.route_id = r.id) AS print_count,
             r.thumbnail_path,
             r.trip_date,
             r.created_at,
             CASE WHEN r.user_id = $2 THEN 'owner' ELSE rs.permission END AS access_role,
             COALESCE(o.username, '') AS owner_username,
             COALESCE(NULLIF(o.display_name, ''), o.username, '') AS owner_display_name,
             (SELECT COUNT(*) FROM route_shares s2 WHERE s2.route_id = r.id) AS shared_with_count
         FROM routes r
         LEFT JOIN users o ON o.id = r.user_id
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $2
         LEFT JOIN route_stats_exclusions rse ON rse.route_id = r.id AND rse.user_id = $2
         WHERE r.id = $1",
    )
    .bind(id)
    .bind(user_id)
    .fetch_optional(db)
    .await
}

pub async fn find_missing_thumbnails_for_user(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<MissingThumbnailRow>, sqlx::Error> {
    sqlx::query_as::<_, MissingThumbnailRow>(
        "SELECT r.id, r.geojson
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         WHERE r.thumbnail_path IS NULL
           AND (r.user_id = $1 OR rs.user_id IS NOT NULL)",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn find_all_geometries_for_user(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<RouteGeometryRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteGeometryRow>(
        "SELECT
             r.id,
             r.name,
             r.distance_m,
             r.ascent_m,
             r.tags,
             r.planned_for_print,
             (SELECT COUNT(*) FROM route_prints rp WHERE rp.route_id = r.id) AS print_count,
             r.geojson,
             CASE WHEN r.user_id = $1 THEN 'owner' ELSE rs.permission END AS access_role
         FROM routes r
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $1
         WHERE r.user_id = $1 OR rs.user_id IS NOT NULL
         ORDER BY r.id DESC",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn find_by_id_for_user(
    db: &PgPool,
    id: Uuid,
    user_id: Uuid,
) -> Result<Option<RouteRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteRow>(
        "SELECT
             r.id,
             r.name,
             r.distance_m,
             r.descent_m,
             r.ascent_m,
             r.elevation_profile,
             rsc.studio_config,
             r.geojson,
             r.tags,
             r.planned_for_print,
             (rse.route_id IS NOT NULL) AS exclude_from_stats,
             (SELECT COUNT(*) FROM route_prints rp WHERE rp.route_id = r.id) AS print_count,
             r.thumbnail_path,
             r.trip_date,
             r.created_at,
             CASE WHEN r.user_id = $2 THEN 'owner' ELSE rs.permission END AS access_role,
             COALESCE(o.username, '') AS owner_username,
             COALESCE(NULLIF(o.display_name, ''), o.username, '') AS owner_display_name,
             (SELECT COUNT(*) FROM route_shares s2 WHERE s2.route_id = r.id) AS shared_with_count
         FROM routes r
         LEFT JOIN users o ON o.id = r.user_id
         LEFT JOIN route_shares rs ON rs.route_id = r.id AND rs.user_id = $2
         LEFT JOIN route_studio_configs rsc ON rsc.route_id = r.id AND rsc.user_id = $2
         LEFT JOIN route_stats_exclusions rse ON rse.route_id = r.id AND rse.user_id = $2
         WHERE r.id = $1
           AND (r.user_id = $2 OR rs.user_id IS NOT NULL)",
    )
    .bind(id)
    .bind(user_id)
    .fetch_optional(db)
    .await
}
