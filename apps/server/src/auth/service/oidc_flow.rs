use super::super::{
    config::AuthConfig,
    crypto::{generate_random_token, pkce_challenge, sha256_bytes},
    error::AuthError,
    model::{OnAdminLoginHook, Role},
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
    RedirectError {
        code: &'static str,
        clear_session: bool,
    },
}

pub fn validate_login_issuer(config: &AuthConfig, iss: Option<&str>) -> Result<(), AuthError> {
    if let Some(provided) = iss
        && !config.matches_issuer(provided)
    {
        tracing::warn!(
            provided_iss = provided,
            "Rejected OIDC login initiation with mismatched issuer"
        );
        return Err(AuthError::InvalidIssuer);
    }
    Ok(())
}

pub async fn start_login(
    db: &PgPool,
    config: &AuthConfig,
    oidc: &OidcClient,
    return_to: &str,
    iss: Option<&str>,
) -> Result<StartLoginOutcome, AuthError> {
    validate_login_issuer(config, iss)?;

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

async fn revoke_old_session(db: &PgPool, old_session_cookie: Option<&str>) {
    if let Some(old_raw) = old_session_cookie {
        let _ = repo::delete_session_by_hash(db, &sha256_bytes(old_raw)).await;
    }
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
        let verified_tx = match (
            params.state.filter(|s| !s.is_empty()),
            params.tx_cookie.filter(|s| !s.is_empty()),
        ) {
            (Some(raw_state), Some(raw_tx)) => {
                let state_hash = sha256_bytes(raw_state);
                let tx_hash = sha256_bytes(raw_tx);
                repo::consume_auth_request(db, &state_hash, &tx_hash)
                    .await?
                    .is_some()
            }
            _ => false,
        };
        if verified_tx {
            revoke_old_session(db, params.old_session_cookie).await;
        }
        let mapped = if oidc_err == "access_denied" {
            "access_denied"
        } else {
            "oidc_failed"
        };
        return Ok(CallbackOutcome::RedirectError {
            code: mapped,
            clear_session: verified_tx,
        });
    }

    let (Some(code), Some(raw_state), Some(raw_tx)) = (
        params.code.filter(|s| !s.is_empty()),
        params.state.filter(|s| !s.is_empty()),
        params.tx_cookie.filter(|s| !s.is_empty()),
    ) else {
        tracing::warn!("OIDC callback missing code, state, or transaction cookie");
        return Ok(CallbackOutcome::RedirectError {
            code: "oidc_failed",
            clear_session: false,
        });
    };

    let state_hash = sha256_bytes(raw_state);
    let tx_hash = sha256_bytes(raw_tx);

    let Some(auth_req) = repo::consume_auth_request(db, &state_hash, &tx_hash).await? else {
        tracing::warn!("OIDC callback state/tx invalid or expired");
        return Ok(CallbackOutcome::RedirectError {
            code: "oidc_failed",
            clear_session: false,
        });
    };

    let identity = match oidc
        .exchange_and_verify(code, &auth_req.pkce_verifier, &auth_req.nonce)
        .await
    {
        Ok(ident) => ident,
        Err(err) => {
            tracing::warn!(error = %err, "OIDC token exchange/verification failed");
            revoke_old_session(db, params.old_session_cookie).await;
            return Ok(CallbackOutcome::RedirectError {
                code: "oidc_failed",
                clear_session: true,
            });
        }
    };

    if !config.is_allowed(&identity.groups) {
        tracing::warn!(
            username = %identity.username,
            groups = ?identity.groups,
            "OIDC user denied by RIDGE_OIDC_ALLOWED_GROUPS"
        );
        revoke_old_session(db, params.old_session_cookie).await;
        return Ok(CallbackOutcome::RedirectError {
            code: "access_denied",
            clear_session: true,
        });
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
        revoke_old_session(db, params.old_session_cookie).await;
        return Ok(CallbackOutcome::RedirectError {
            code: "account_disabled",
            clear_session: true,
        });
    }

    if user.role == "admin"
        && let Some(hook) = on_admin_login
    {
        hook(user.id, user.username.clone()).await;
    }

    revoke_old_session(db, params.old_session_cookie).await;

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
) -> Result<Option<Uuid>, AuthError> {
    let (issuer, subject) = oidc.verify_logout_token(logout_token).await?;
    let (user_id, deleted) = repo::delete_sessions_by_oidc_subject(db, &issuer, &subject).await?;

    tracing::info!(
        oidc_subject = %subject,
        revoked_sessions = deleted,
        "Processed OIDC back-channel logout"
    );
    Ok(user_id)
}
