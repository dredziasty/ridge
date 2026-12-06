use super::entity::RoutePrintRow;
use chrono::{DateTime, Utc};
use serde_json::Value;
use sqlx::{PgPool, types::Json as SqlxJson};
use uuid::Uuid;

pub struct InsertPrintParams<'a> {
    pub route_id: Uuid,
    pub label: &'a str,
    pub mode: &'a str,
    pub preset_name: Option<&'a str>,
    pub dimensions_mm: Option<&'a str>,
    pub notes: &'a str,
    pub studio_config: Option<&'a Value>,
    pub printed_at: Option<DateTime<Utc>>,
    pub clear_planned: bool,
}

pub async fn list_prints(db: &PgPool, route_id: Uuid) -> Result<Vec<RoutePrintRow>, sqlx::Error> {
    sqlx::query_as::<_, RoutePrintRow>(
        "SELECT id, route_id, label, mode, preset_name, dimensions_mm, notes, studio_config, printed_at
         FROM route_prints
         WHERE route_id = $1
         ORDER BY printed_at DESC, created_at DESC",
    )
    .bind(route_id)
    .fetch_all(db)
    .await
}

pub async fn insert_print(
    db: &PgPool,
    params: InsertPrintParams<'_>,
) -> Result<Option<RoutePrintRow>, sqlx::Error> {
    let mut tx = db.begin().await?;

    let exists: bool = sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM routes WHERE id = $1)")
        .bind(params.route_id)
        .fetch_one(&mut *tx)
        .await?;
    if !exists {
        return Ok(None);
    }

    let row = sqlx::query_as::<_, RoutePrintRow>(
        "INSERT INTO route_prints (route_id, label, mode, preset_name, dimensions_mm, notes, studio_config, printed_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8, NOW()))
         RETURNING id, route_id, label, mode, preset_name, dimensions_mm, notes, studio_config, printed_at",
    )
    .bind(params.route_id)
    .bind(params.label)
    .bind(params.mode)
    .bind(params.preset_name)
    .bind(params.dimensions_mm)
    .bind(params.notes)
    .bind(params.studio_config.map(SqlxJson))
    .bind(params.printed_at)
    .fetch_one(&mut *tx)
    .await?;

    if params.clear_planned {
        sqlx::query("UPDATE routes SET planned_for_print = FALSE, updated_at = NOW() WHERE id = $1")
            .bind(params.route_id)
            .execute(&mut *tx)
            .await?;
    }

    tx.commit().await?;
    Ok(Some(row))
}

pub async fn delete_print(
    db: &PgPool,
    route_id: Uuid,
    print_id: Uuid,
) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("DELETE FROM route_prints WHERE route_id = $1 AND id = $2")
        .bind(route_id)
        .bind(print_id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}

pub async fn upsert_studio_config(
    db: &PgPool,
    route_id: Uuid,
    user_id: Uuid,
    config: &Value,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO route_studio_configs (route_id, user_id, studio_config, updated_at)
         VALUES ($1, $2, $3, NOW())
         ON CONFLICT (route_id, user_id)
         DO UPDATE SET studio_config = EXCLUDED.studio_config, updated_at = NOW()",
    )
    .bind(route_id)
    .bind(user_id)
    .bind(SqlxJson(config))
    .execute(db)
    .await?;
    Ok(())
}
