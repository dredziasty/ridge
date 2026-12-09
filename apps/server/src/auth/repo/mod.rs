mod mobile;

#[cfg(test)]
pub use mobile::delete_user_by_id;
pub use mobile::{consume_mobile_auth_code, find_user_by_id, insert_mobile_auth_code};

use chrono::{DateTime, Utc};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

#[derive(FromRow)]
pub struct SessionUserRow {
    pub session_id: Uuid,
    pub user_id: Uuid,
    pub username: String,
    pub display_name: String,
    pub role: String,
    pub created_at: DateTime<Utc>,
    pub last_seen_at: DateTime<Utc>,
}

#[derive(FromRow)]
pub struct OidcAuthRequestRow {
    pub nonce: String,
    pub pkce_verifier: String,
    pub return_to: String,
    pub mobile_code_challenge: Option<String>,
    pub mobile_redirect_uri: Option<String>,
}

#[derive(FromRow)]
pub struct UserRow {
    pub id: Uuid,
    pub username: String,
    pub role: String,
    pub is_active: bool,
}

#[derive(FromRow)]
pub struct PeerUserRow {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
}

pub struct InsertAuthRequestParams<'a> {
    pub state_hash: &'a [u8],
    pub tx_hash: &'a [u8],
    pub nonce: &'a str,
    pub pkce_verifier: &'a str,
    pub return_to: &'a str,
    pub mobile_code_challenge: Option<&'a str>,
    pub mobile_redirect_uri: Option<&'a str>,
    pub expires_at: DateTime<Utc>,
}

pub async fn insert_auth_request(
    db: &PgPool,
    params: InsertAuthRequestParams<'_>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO oidc_auth_requests (
             state_hash,
             tx_hash,
             nonce,
             pkce_verifier,
             return_to,
             mobile_code_challenge,
             mobile_redirect_uri,
             expires_at
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)",
    )
    .bind(params.state_hash)
    .bind(params.tx_hash)
    .bind(params.nonce)
    .bind(params.pkce_verifier)
    .bind(params.return_to)
    .bind(params.mobile_code_challenge)
    .bind(params.mobile_redirect_uri)
    .bind(params.expires_at)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn consume_auth_request(
    db: &PgPool,
    state_hash: &[u8],
    tx_hash: &[u8],
) -> Result<Option<OidcAuthRequestRow>, sqlx::Error> {
    sqlx::query_as::<_, OidcAuthRequestRow>(
        "DELETE FROM oidc_auth_requests
         WHERE state_hash = $1
           AND tx_hash = $2
           AND expires_at > NOW()
         RETURNING nonce, pkce_verifier, return_to, mobile_code_challenge, mobile_redirect_uri",
    )
    .bind(state_hash)
    .bind(tx_hash)
    .fetch_optional(db)
    .await
}

pub async fn upsert_oidc_user(
    db: &PgPool,
    issuer: &str,
    subject: &str,
    username: &str,
    display_name: &str,
    role: &str,
) -> Result<UserRow, sqlx::Error> {
    sqlx::query_as::<_, UserRow>(
        "INSERT INTO users (oidc_issuer, oidc_subject, username, display_name, role, last_login_at)
         VALUES ($1, $2, $3, $4, $5, NOW())
         ON CONFLICT (oidc_issuer, oidc_subject) DO UPDATE
         SET username = EXCLUDED.username,
             display_name = EXCLUDED.display_name,
             role = EXCLUDED.role,
             last_login_at = NOW(),
             updated_at = NOW()
         RETURNING id, username, role, is_active",
    )
    .bind(issuer)
    .bind(subject)
    .bind(username)
    .bind(display_name)
    .bind(role)
    .fetch_one(db)
    .await
}

pub async fn create_session(
    db: &PgPool,
    user_id: Uuid,
    token_hash: &[u8],
    user_agent: &str,
    expires_at: DateTime<Utc>,
) -> Result<Uuid, sqlx::Error> {
    sqlx::query_scalar(
        "INSERT INTO sessions (user_id, token_hash, user_agent, expires_at)
         VALUES ($1, $2, $3, $4)
         RETURNING id",
    )
    .bind(user_id)
    .bind(token_hash)
    .bind(user_agent)
    .bind(expires_at)
    .fetch_one(db)
    .await
}

pub async fn find_valid_session(
    db: &PgPool,
    token_hash: &[u8],
) -> Result<Option<SessionUserRow>, sqlx::Error> {
    sqlx::query_as::<_, SessionUserRow>(
        "SELECT
             s.id AS session_id,
             u.id AS user_id,
             u.username,
             u.display_name,
             u.role,
             s.created_at,
             s.last_seen_at
         FROM sessions s
         JOIN users u ON u.id = s.user_id
         WHERE s.token_hash = $1
           AND s.expires_at > NOW()
           AND u.is_active = TRUE",
    )
    .bind(token_hash)
    .fetch_optional(db)
    .await
}

pub async fn find_user_map_settings(
    db: &PgPool,
    user_id: Uuid,
) -> Result<Option<serde_json::Value>, sqlx::Error> {
    sqlx::query_scalar("SELECT map_settings FROM users WHERE id = $1")
        .bind(user_id)
        .fetch_optional(db)
        .await
}

pub async fn touch_session(
    db: &PgPool,
    session_id: Uuid,
    new_expires_at: DateTime<Utc>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE sessions
         SET last_seen_at = NOW(), expires_at = $2
         WHERE id = $1",
    )
    .bind(session_id)
    .bind(new_expires_at)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn delete_session_by_hash(db: &PgPool, token_hash: &[u8]) -> Result<(), sqlx::Error> {
    sqlx::query("DELETE FROM sessions WHERE token_hash = $1")
        .bind(token_hash)
        .execute(db)
        .await?;
    Ok(())
}

pub async fn delete_session_by_id(db: &PgPool, session_id: Uuid) -> Result<(), sqlx::Error> {
    sqlx::query("DELETE FROM sessions WHERE id = $1")
        .bind(session_id)
        .execute(db)
        .await?;
    Ok(())
}

pub async fn delete_all_user_sessions(db: &PgPool, user_id: Uuid) -> Result<u64, sqlx::Error> {
    let res = sqlx::query("DELETE FROM sessions WHERE user_id = $1")
        .bind(user_id)
        .execute(db)
        .await?;
    Ok(res.rows_affected())
}

pub async fn delete_sessions_by_oidc_subject(
    db: &PgPool,
    oidc_issuer: &str,
    oidc_subject: &str,
) -> Result<(Option<Uuid>, u64), sqlx::Error> {
    let user_id: Option<Uuid> = sqlx::query_scalar(
        "SELECT id FROM users WHERE oidc_issuer = $1 AND oidc_subject = $2",
    )
    .bind(oidc_issuer)
    .bind(oidc_subject)
    .fetch_optional(db)
    .await?;

    let Some(uid) = user_id else {
        return Ok((None, 0));
    };

    let res = sqlx::query("DELETE FROM sessions WHERE user_id = $1")
        .bind(uid)
        .execute(db)
        .await?;
    Ok((Some(uid), res.rows_affected()))
}

pub async fn list_active_peers(
    db: &PgPool,
    exclude_user_id: Uuid,
) -> Result<Vec<PeerUserRow>, sqlx::Error> {
    sqlx::query_as::<_, PeerUserRow>(
        "SELECT id, username, display_name
         FROM users
         WHERE is_active = TRUE AND id <> $1
         ORDER BY LOWER(display_name) ASC, LOWER(username) ASC",
    )
    .bind(exclude_user_id)
    .fetch_all(db)
    .await
}

pub async fn update_user_map_settings(
    db: &PgPool,
    user_id: Uuid,
    map_settings: &serde_json::Value,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE users
         SET map_settings = $2, updated_at = NOW()
         WHERE id = $1",
    )
    .bind(user_id)
    .bind(map_settings)
    .execute(db)
    .await?;
    Ok(())
}

pub struct CleanupCounts {
    pub sessions: u64,
    pub requests: u64,
    pub mobile_codes: u64,
}

pub async fn cleanup_expired(db: &PgPool) -> Result<CleanupCounts, sqlx::Error> {
    let sessions = sqlx::query("DELETE FROM sessions WHERE expires_at <= NOW()")
        .execute(db)
        .await?
        .rows_affected();
    let requests = sqlx::query("DELETE FROM oidc_auth_requests WHERE expires_at <= NOW()")
        .execute(db)
        .await?
        .rows_affected();
    let mobile_codes = sqlx::query("DELETE FROM mobile_auth_codes WHERE expires_at <= NOW()")
        .execute(db)
        .await?
        .rows_affected();
    Ok(CleanupCounts {
        sessions,
        requests,
        mobile_codes,
    })
}
