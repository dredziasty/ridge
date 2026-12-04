use super::entity::RouteShareRow;
use sqlx::PgPool;
use uuid::Uuid;

pub async fn list_shares(db: &PgPool, route_id: Uuid) -> Result<Vec<RouteShareRow>, sqlx::Error> {
    sqlx::query_as::<_, RouteShareRow>(
        "SELECT
             rs.user_id,
             u.username,
             u.display_name,
             rs.permission,
             rs.created_at
         FROM route_shares rs
         JOIN users u ON u.id = rs.user_id
         WHERE rs.route_id = $1
         ORDER BY LOWER(u.display_name) ASC, LOWER(u.username) ASC",
    )
    .bind(route_id)
    .fetch_all(db)
    .await
}

pub async fn upsert_share(
    db: &PgPool,
    route_id: Uuid,
    target_user_id: Uuid,
    permission: &str,
    shared_by: Uuid,
) -> Result<Option<RouteShareRow>, sqlx::Error> {
    let target_active: bool =
        sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM users WHERE id = $1 AND is_active = TRUE)")
            .bind(target_user_id)
            .fetch_one(db)
            .await?;
    if !target_active {
        return Ok(None);
    }

    sqlx::query(
        "INSERT INTO route_shares (route_id, user_id, permission, shared_by)
         VALUES ($1, $2, $3, $4)
         ON CONFLICT (route_id, user_id) DO UPDATE
         SET permission = EXCLUDED.permission,
             shared_by = EXCLUDED.shared_by",
    )
    .bind(route_id)
    .bind(target_user_id)
    .bind(permission)
    .bind(shared_by)
    .execute(db)
    .await?;

    sqlx::query_as::<_, RouteShareRow>(
        "SELECT
             rs.user_id,
             u.username,
             u.display_name,
             rs.permission,
             rs.created_at
         FROM route_shares rs
         JOIN users u ON u.id = rs.user_id
         WHERE rs.route_id = $1 AND rs.user_id = $2",
    )
    .bind(route_id)
    .bind(target_user_id)
    .fetch_optional(db)
    .await
}

pub async fn delete_share(
    db: &PgPool,
    route_id: Uuid,
    target_user_id: Uuid,
) -> Result<bool, sqlx::Error> {
    let res = sqlx::query("DELETE FROM route_shares WHERE route_id = $1 AND user_id = $2")
        .bind(route_id)
        .bind(target_user_id)
        .execute(db)
        .await?;
    Ok(res.rows_affected() > 0)
}
