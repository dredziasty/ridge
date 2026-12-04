use chrono::{DateTime, Utc};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

#[derive(FromRow)]
pub struct DbOverviewRow {
    pub database_name: String,
    pub total_bytes: i64,
}

#[derive(FromRow)]
pub struct DbTableRow {
    pub name: String,
    pub total_bytes: i64,
    pub table_bytes: i64,
    pub index_bytes: i64,
    pub row_estimate: i64,
}

#[derive(FromRow)]
pub struct AdminUserRow {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
    pub role: String,
    pub is_active: bool,
    pub route_count: i64,
    pub active_sessions: i64,
    pub created_at: DateTime<Utc>,
    pub last_login_at: Option<DateTime<Utc>>,
}

pub async fn fetch_db_overview(db: &PgPool) -> Result<DbOverviewRow, sqlx::Error> {
    sqlx::query_as::<_, DbOverviewRow>(
        "SELECT
             current_database()::text AS database_name,
             pg_database_size(current_database())::bigint AS total_bytes",
    )
    .fetch_one(db)
    .await
}

pub async fn fetch_db_tables(db: &PgPool) -> Result<Vec<DbTableRow>, sqlx::Error> {
    sqlx::query_as::<_, DbTableRow>(
        "SELECT
             relname::text AS name,
             pg_total_relation_size(relid)::bigint AS total_bytes,
             pg_table_size(relid)::bigint AS table_bytes,
             pg_indexes_size(relid)::bigint AS index_bytes,
             GREATEST(n_live_tup, 0)::bigint AS row_estimate
         FROM pg_stat_user_tables
         WHERE schemaname = 'public'
           AND relname NOT IN ('_sqlx_migrations', 'spatial_ref_sys')
         ORDER BY pg_total_relation_size(relid) DESC, relname ASC",
    )
    .fetch_all(db)
    .await
}

pub async fn list_users(db: &PgPool) -> Result<Vec<AdminUserRow>, sqlx::Error> {
    sqlx::query_as::<_, AdminUserRow>(
        "SELECT
             u.id,
             u.username,
             u.display_name,
             u.role,
             u.is_active,
             (SELECT COUNT(*) FROM routes r WHERE r.user_id = u.id) AS route_count,
             (SELECT COUNT(*) FROM sessions s WHERE s.user_id = u.id AND s.expires_at > NOW()) AS active_sessions,
             u.created_at,
             u.last_login_at
         FROM users u
         ORDER BY (u.role = 'admin') DESC, u.created_at ASC",
    )
    .fetch_all(db)
    .await
}

pub async fn set_user_active(
    db: &PgPool,
    target_id: Uuid,
    is_active: bool,
) -> Result<bool, sqlx::Error> {
    let mut tx = db.begin().await?;
    let updated = sqlx::query(
        "UPDATE users
         SET is_active = $2, updated_at = NOW()
         WHERE id = $1",
    )
    .bind(target_id)
    .bind(is_active)
    .execute(&mut *tx)
    .await?
    .rows_affected();

    if updated == 0 {
        return Ok(false);
    }

    if !is_active {
        sqlx::query("DELETE FROM sessions WHERE user_id = $1")
            .bind(target_id)
            .execute(&mut *tx)
            .await?;
    }

    tx.commit().await?;
    Ok(true)
}

pub async fn user_exists(db: &PgPool, target_id: Uuid) -> Result<bool, sqlx::Error> {
    sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM users WHERE id = $1)")
        .bind(target_id)
        .fetch_one(db)
        .await
}
