use chrono::{DateTime, Utc};
use serde_json::Value;
use sqlx::{FromRow, PgPool, Postgres, Transaction, types::Json as SqlxJson};
use uuid::Uuid;

#[derive(FromRow)]
pub struct PresetRow {
    pub id: Uuid,
    pub user_id: Option<Uuid>,
    pub name: String,
    pub description: String,
    pub is_default: bool,
    pub config: SqlxJson<Value>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

pub async fn find_all_for_user(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Vec<PresetRow>, sqlx::Error> {
    sqlx::query_as::<_, PresetRow>(
        "SELECT id, user_id, name, description, is_default, config, created_at, updated_at
         FROM studio_presets
         WHERE user_id IS NULL OR user_id = $1
         ORDER BY (user_id IS NOT NULL) DESC, is_default DESC, updated_at DESC, name ASC",
    )
    .bind(user_id)
    .fetch_all(db)
    .await
}

pub async fn find_by_id(db: &PgPool, id: Uuid) -> Result<Option<PresetRow>, sqlx::Error> {
    sqlx::query_as::<_, PresetRow>(
        "SELECT id, user_id, name, description, is_default, config, created_at, updated_at
         FROM studio_presets
         WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(db)
    .await
}

pub async fn clear_default_in_scope(
    tx: &mut Transaction<'_, Postgres>,
    owner_user_id: Option<Uuid>,
    exclude_id: Option<Uuid>,
) -> Result<(), sqlx::Error> {
    match (owner_user_id, exclude_id) {
        (Some(uid), Some(excl)) => {
            sqlx::query(
                "UPDATE studio_presets
                 SET is_default = FALSE
                 WHERE user_id = $1 AND is_default = TRUE AND id <> $2",
            )
            .bind(uid)
            .bind(excl)
            .execute(&mut **tx)
            .await?;
        }
        (Some(uid), None) => {
            sqlx::query(
                "UPDATE studio_presets
                 SET is_default = FALSE
                 WHERE user_id = $1 AND is_default = TRUE",
            )
            .bind(uid)
            .execute(&mut **tx)
            .await?;
        }
        (None, Some(excl)) => {
            sqlx::query(
                "UPDATE studio_presets
                 SET is_default = FALSE
                 WHERE user_id IS NULL AND is_default = TRUE AND id <> $1",
            )
            .bind(excl)
            .execute(&mut **tx)
            .await?;
        }
        (None, None) => {
            sqlx::query(
                "UPDATE studio_presets
                 SET is_default = FALSE
                 WHERE user_id IS NULL AND is_default = TRUE",
            )
            .execute(&mut **tx)
            .await?;
        }
    }
    Ok(())
}

pub async fn insert_in_tx(
    tx: &mut Transaction<'_, Postgres>,
    owner_user_id: Option<Uuid>,
    name: &str,
    description: &str,
    is_default: bool,
    config: &Value,
) -> Result<PresetRow, sqlx::Error> {
    sqlx::query_as::<_, PresetRow>(
        "INSERT INTO studio_presets (user_id, name, description, is_default, config)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id, user_id, name, description, is_default, config, created_at, updated_at",
    )
    .bind(owner_user_id)
    .bind(name)
    .bind(description)
    .bind(is_default)
    .bind(SqlxJson(config))
    .fetch_one(&mut **tx)
    .await
}

pub async fn update_in_tx(
    tx: &mut Transaction<'_, Postgres>,
    id: Uuid,
    name: Option<&str>,
    description: Option<&str>,
    is_default: Option<bool>,
    config: Option<&Value>,
) -> Result<Option<PresetRow>, sqlx::Error> {
    sqlx::query_as::<_, PresetRow>(
        "UPDATE studio_presets
         SET name = COALESCE($2, name),
             description = COALESCE($3, description),
             is_default = COALESCE($4, is_default),
             config = COALESCE($5, config),
             updated_at = NOW()
         WHERE id = $1
         RETURNING id, user_id, name, description, is_default, config, created_at, updated_at",
    )
    .bind(id)
    .bind(name)
    .bind(description)
    .bind(is_default)
    .bind(config.map(SqlxJson))
    .fetch_optional(&mut **tx)
    .await
}

pub async fn delete(db: &PgPool, id: Uuid) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("DELETE FROM studio_presets WHERE id = $1")
        .bind(id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}
