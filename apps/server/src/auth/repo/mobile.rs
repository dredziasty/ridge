use chrono::{DateTime, Utc};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

#[derive(FromRow)]
pub struct MobileAuthCodeRow {
    pub user_id: Uuid,
    pub code_challenge: String,
}

#[derive(FromRow)]
pub struct UserDetailsRow {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
    pub role: String,
    pub is_active: bool,
}

pub async fn insert_mobile_auth_code(
    db: &PgPool,
    code_hash: &[u8],
    user_id: Uuid,
    code_challenge: &str,
    expires_at: DateTime<Utc>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO mobile_auth_codes (code_hash, user_id, code_challenge, expires_at)
         VALUES ($1, $2, $3, $4)",
    )
    .bind(code_hash)
    .bind(user_id)
    .bind(code_challenge)
    .bind(expires_at)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn consume_mobile_auth_code(
    db: &PgPool,
    code_hash: &[u8],
) -> Result<Option<MobileAuthCodeRow>, sqlx::Error> {
    sqlx::query_as::<_, MobileAuthCodeRow>(
        "DELETE FROM mobile_auth_codes
         WHERE code_hash = $1
           AND expires_at > NOW()
         RETURNING user_id, code_challenge",
    )
    .bind(code_hash)
    .fetch_optional(db)
    .await
}

pub async fn find_user_by_id(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Option<UserDetailsRow>, sqlx::Error> {
    sqlx::query_as::<_, UserDetailsRow>(
        "SELECT id, username, display_name, role, is_active
         FROM users
         WHERE id = $1",
    )
    .bind(user_id)
    .fetch_optional(db)
    .await
}

#[cfg(test)]
pub async fn delete_user_by_id(db: &PgPool, user_id: Uuid) -> Result<(), sqlx::Error> {
    sqlx::query("DELETE FROM users WHERE id = $1")
        .bind(user_id)
        .execute(db)
        .await?;
    Ok(())
}
