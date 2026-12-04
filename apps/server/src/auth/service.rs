use super::{
    config::AuthConfig,
    crypto::{generate_random_token, pkce_challenge, sha256_bytes},
    error::AuthError,
    model::{CurrentUser, OnAdminLoginHook, PeerUser, Role, UserMapSettings, UserProfile},
    oidc::OidcClient,
    repo,
};
use chrono::{Duration, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub const OIDC_TX_TTL_SECS: i64 = 600;

pub struct StartedLogin {
    pub auth_url: String,
    pub tx_token: String,
}

pub enum StartLoginOutcome {
    Started(StartedLogin),
    OidcUnavailable,
}

pub struct CallbackParams<'a> {
    pub code: Option<&'a str>,
    pub state: Option<&'a str>,
    pub oidc_error: Option<&'a str>,
    pub tx_cookie: Option<&'a str>,
    pub old_session_cookie: Option<&'a str>,
    pub user_agent: &'a str,
}

pub struct CompletedLogin {
    pub session_token: String,
    pub ttl_secs: i64,
    pub return_to: String,
}

pub enum CallbackOutcome {
    Completed(CompletedLogin),
    RedirectError(&'static str),
}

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

async fn load_map_settings(db: &PgPool, user_id: Uuid) -> Result<UserMapSettings, AuthError> {
    let raw = repo::find_user_map_settings(db, user_id).await?;
    Ok(raw
        .map(UserMapSettings::from_json_value)
        .unwrap_or_default())
}

pub async fn start_login(
    db: &PgPool,
    oidc: &OidcClient,
    return_to: &str,
) -> Result<StartLoginOutcome, AuthError> {
    let (state_token, state_hash) = generate_random_token()?;
    let (tx_token, tx_hash) = generate_random_token()?;
    let (nonce, _) = generate_random_token()?;
    let (pkce_verifier, _) = generate_random_token()?;
    let code_challenge = pkce_challenge(&pkce_verifier);

    let auth_url = match oidc
        .build_authorization_url(&state_token, &nonce, &code_challenge)
        .await
    {
        Ok(url) => url,
        Err(err) => {
            tracing::error!(error = %err, "Failed to initiate OIDC login");
            return Ok(StartLoginOutcome::OidcUnavailable);
        }
    };

    let expires_at = Utc::now() + Duration::seconds(OIDC_TX_TTL_SECS);
    repo::insert_auth_request(
        db,
        &state_hash,
        &tx_hash,
        &nonce,
        &pkce_verifier,
        return_to,
        expires_at,
    )
    .await?;

    Ok(StartLoginOutcome::Started(StartedLogin {
        auth_url,
        tx_token,
    }))
}

pub async fn complete_callback(
    db: &PgPool,
    config: &AuthConfig,
    oidc: &OidcClient,
    on_admin_login: Option<&OnAdminLoginHook>,
    params: CallbackParams<'_>,
) -> Result<CallbackOutcome, AuthError> {
    if let Some(oidc_err) = params.oidc_error {
        tracing::warn!(oidc_error = oidc_err, "OIDC provider returned error");
        let mapped = if oidc_err == "access_denied" {
            "access_denied"
        } else {
            "oidc_failed"
        };
        return Ok(CallbackOutcome::RedirectError(mapped));
    }

    let (Some(code), Some(raw_state), Some(raw_tx)) = (
        params.code.filter(|s| !s.is_empty()),
        params.state.filter(|s| !s.is_empty()),
        params.tx_cookie.filter(|s| !s.is_empty()),
    ) else {
        tracing::warn!("OIDC callback missing code, state, or transaction cookie");
        return Ok(CallbackOutcome::RedirectError("oidc_failed"));
    };

    let state_hash = sha256_bytes(raw_state);
    let tx_hash = sha256_bytes(raw_tx);

    let Some(auth_req) = repo::consume_auth_request(db, &state_hash, &tx_hash).await? else {
        tracing::warn!("OIDC callback state/tx invalid or expired");
        return Ok(CallbackOutcome::RedirectError("oidc_failed"));
    };

    let identity = match oidc
        .exchange_and_verify(code, &auth_req.pkce_verifier, &auth_req.nonce)
        .await
    {
        Ok(ident) => ident,
        Err(err) => {
            tracing::warn!(error = %err, "OIDC token exchange/verification failed");
            return Ok(CallbackOutcome::RedirectError("oidc_failed"));
        }
    };

    if !config.is_allowed(&identity.groups) {
        tracing::warn!(
            username = %identity.username,
            groups = ?identity.groups,
            "OIDC user denied by RIDGE_OIDC_ALLOWED_GROUPS"
        );
        return Ok(CallbackOutcome::RedirectError("access_denied"));
    }

    let role = if config.is_admin(&identity.groups) {
        Role::Admin
    } else {
        Role::User
    };

    let user = repo::upsert_oidc_user(
        db,
        &identity.issuer,
        &identity.subject,
        &identity.username,
        &identity.display_name,
        role.as_str(),
    )
    .await?;

    if !user.is_active {
        tracing::warn!(
            user_id = %user.id,
            username = %user.username,
            "Deactivated user attempted OIDC login"
        );
        return Ok(CallbackOutcome::RedirectError("account_disabled"));
    }

    if user.role == "admin"
        && let Some(hook) = on_admin_login
    {
        hook(user.id, user.username.clone()).await;
    }

    if let Some(old_raw) = params.old_session_cookie {
        let _ = repo::delete_session_by_hash(db, &sha256_bytes(old_raw)).await;
    }

    let (session_token, session_hash) = generate_random_token()?;
    let ttl_secs = config.session_ttl_secs();
    let expires_at = Utc::now() + Duration::seconds(ttl_secs);
    let user_agent: String = params.user_agent.chars().take(256).collect();

    repo::create_session(db, user.id, &session_hash, &user_agent, expires_at).await?;

    tracing::info!(
        user_id = %user.id,
        username = %user.username,
        role = %user.role,
        "User authenticated via OIDC"
    );

    Ok(CallbackOutcome::Completed(CompletedLogin {
        session_token,
        ttl_secs,
        return_to: auth_req.return_to,
    }))
}

pub async fn logout(
    db: &PgPool,
    oidc: &OidcClient,
    raw_token: Option<&str>,
) -> Result<Option<String>, AuthError> {
    if let Some(token) = raw_token {
        let token_hash = sha256_bytes(token);
        let _ = repo::delete_session_by_hash(db, &token_hash).await;
    }
    Ok(oidc.end_session_endpoint().await)
}

pub async fn backchannel_logout(
    db: &PgPool,
    oidc: &OidcClient,
    logout_token: &str,
) -> Result<u64, AuthError> {
    let (issuer, subject) = oidc.verify_logout_token(logout_token).await?;
    let deleted = repo::delete_sessions_by_oidc_subject(db, &issuer, &subject).await?;

    tracing::info!(
        oidc_subject = %subject,
        revoked_sessions = deleted,
        "Processed OIDC back-channel logout"
    );
    Ok(deleted)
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

pub use repo::CleanupCounts;

pub async fn cleanup_expired(db: &PgPool) -> Result<CleanupCounts, AuthError> {
    Ok(repo::cleanup_expired(db).await?)
}
