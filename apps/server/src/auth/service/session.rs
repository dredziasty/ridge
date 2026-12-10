use super::super::{
    config::AuthConfig,
    crypto::sha256_bytes,
    error::AuthError,
    model::{CurrentUser, MapSettingsPatch, PeerUser, Role, UserMapSettings, UserProfile},
    repo::{self, CleanupCounts},
};
use chrono::{Duration, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub async fn auth_status(
    db: &PgPool,
    config: &AuthConfig,
    raw_token: Option<&str>,
) -> Result<Option<UserProfile>, AuthError> {
    let Some(token) = raw_token else {
        return Ok(None);
    };

    let token_hash = sha256_bytes(token);
    let Some(session) = repo::find_valid_session(db, &token_hash).await? else {
        return Ok(None);
    };

    let max_expires = session.created_at + Duration::seconds(config.session_max_age_secs());
    if Utc::now() >= max_expires {
        let _ = repo::delete_session_by_id(db, session.session_id).await;
        return Ok(None);
    }

    let map_settings = load_map_settings(db, session.user_id).await?;
    Ok(Some(UserProfile {
        user: CurrentUser {
            id: session.user_id,
            username: session.username,
            display_name: session.display_name,
            role: Role::from_db(&session.role),
        },
        map_settings,
    }))
}

pub async fn get_user_profile(
    db: &PgPool,
    user: &CurrentUser,
) -> Result<UserProfile, AuthError> {
    let map_settings = load_map_settings(db, user.id).await?;
    Ok(UserProfile {
        user: user.clone(),
        map_settings,
    })
}

pub(super) async fn load_map_settings(db: &PgPool, user_id: Uuid) -> Result<UserMapSettings, AuthError> {
    let raw = repo::find_user_map_settings(db, user_id).await?;
    Ok(raw
        .map(UserMapSettings::from_json_value)
        .unwrap_or_default())
}

pub async fn validate_session(
    db: &PgPool,
    config: &AuthConfig,
    raw_token: &str,
) -> Result<CurrentUser, AuthError> {
    let token_hash = sha256_bytes(raw_token);
    let session = repo::find_valid_session(db, &token_hash)
        .await?
        .ok_or(AuthError::Unauthorized("Invalid or expired session"))?;

    let now = Utc::now();
    let max_expires = session.created_at + Duration::seconds(config.session_max_age_secs());
    if now >= max_expires {
        let _ = repo::delete_session_by_id(db, session.session_id).await;
        return Err(AuthError::Unauthorized("Session exceeded maximum lifetime"));
    }

    if now - session.last_seen_at > Duration::hours(1) {
        let sliding = now + Duration::seconds(config.session_ttl_secs());
        let new_expires = sliding.min(max_expires);
        let db = db.clone();
        let session_id = session.session_id;
        tokio::spawn(async move {
            let _ = repo::touch_session(&db, session_id, new_expires).await;
        });
    }

    Ok(CurrentUser {
        id: session.user_id,
        username: session.username,
        display_name: session.display_name,
        role: Role::from_db(&session.role),
    })
}

pub async fn update_map_settings(
    db: &PgPool,
    user_id: Uuid,
    settings: UserMapSettings,
) -> Result<(), AuthError> {
    let sanitized = settings.sanitized();
    let value = serde_json::to_value(&sanitized)
        .map_err(|err| AuthError::Internal(format!("Failed to serialize map settings: {err}")))?;
    repo::update_user_map_settings(db, user_id, &value).await?;
    Ok(())
}

pub async fn patch_map_settings(
    db: &PgPool,
    user_id: Uuid,
    patch: MapSettingsPatch,
) -> Result<UserMapSettings, AuthError> {
    let current = load_map_settings(db, user_id).await?;
    let updated = current.apply_patch(patch);
    let value = serde_json::to_value(&updated)
        .map_err(|err| AuthError::Internal(format!("Failed to serialize map settings: {err}")))?;
    repo::update_user_map_settings(db, user_id, &value).await?;
    Ok(updated)
}

pub async fn list_peer_users(db: &PgPool, user_id: Uuid) -> Result<Vec<PeerUser>, AuthError> {
    let rows = repo::list_active_peers(db, user_id).await?;
    Ok(rows
        .into_iter()
        .map(|row| PeerUser {
            id: row.id,
            username: row.username,
            display_name: row.display_name,
        })
        .collect())
}

pub async fn revoke_all_user_sessions(db: &PgPool, user_id: Uuid) -> Result<u64, AuthError> {
    Ok(repo::delete_all_user_sessions(db, user_id).await?)
}

pub async fn cleanup_expired(db: &PgPool) -> Result<CleanupCounts, AuthError> {
    Ok(repo::cleanup_expired(db).await?)
}

#[cfg(test)]
pub async fn create_test_bearer_session(
    db: &PgPool,
    issuer: &str,
    username_prefix: &str,
) -> Result<(Uuid, String), AuthError> {
    use super::super::crypto::generate_random_token;
    let suffix = Uuid::now_v7();
    let user = repo::upsert_oidc_user(
        db,
        issuer,
        &format!("sub-{suffix}"),
        &format!("{username_prefix}_{suffix}"),
        "Test User",
        "user",
    )
    .await?;
    let (token, hash) = generate_random_token()?;
    let expires = Utc::now() + Duration::hours(1);
    repo::create_session(db, user.id, &hash, "Ridge Mobile (Test)", expires).await?;
    Ok((user.id, token))
}

#[cfg(test)]
pub async fn delete_test_user(db: &PgPool, user_id: Uuid) -> Result<(), AuthError> {
    repo::delete_user_by_id(db, user_id).await?;
    Ok(())
}
