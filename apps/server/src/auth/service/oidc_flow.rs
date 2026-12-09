use super::{
    super::{
        config::AuthConfig,
        crypto::{generate_random_token, pkce_challenge, sha256_bytes},
        error::AuthError,
        model::{OnAdminLoginHook, Role},
        oidc::OidcClient,
        repo::{self, InsertAuthRequestParams},
    },
    common::{OIDC_TX_TTL_SECS, StartLoginOutcome, StartedLogin, validate_login_issuer},
    mobile_flow::issue_mobile_auth_code,
};
use chrono::{Duration, Utc};
use sqlx::PgPool;
use uuid::Uuid;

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
    MobileCompleted {
        redirect_uri: String,
        code: String,
    },
    RedirectError {
        code: &'static str,
        clear_session: bool,
    },
    MobileRedirectError {
        redirect_uri: String,
        code: &'static str,
    },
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
        InsertAuthRequestParams {
            state_hash: &state_hash,
            tx_hash: &tx_hash,
            nonce: &nonce,
            pkce_verifier: &pkce_verifier,
            return_to,
            mobile_code_challenge: None,
            mobile_redirect_uri: None,
            expires_at,
        },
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

async fn callback_error(
    db: &PgPool,
    mobile_redirect_uri: Option<String>,
    old_session_cookie: Option<&str>,
    code: &'static str,
    clear_session: bool,
) -> CallbackOutcome {
    if let Some(redirect_uri) = mobile_redirect_uri {
        return CallbackOutcome::MobileRedirectError { redirect_uri, code };
    }
    if clear_session {
        revoke_old_session(db, old_session_cookie).await;
    }
    CallbackOutcome::RedirectError {
        code,
        clear_session,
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
        let consumed = match (
            params.state.filter(|s| !s.is_empty()),
            params.tx_cookie.filter(|s| !s.is_empty()),
        ) {
            (Some(raw_state), Some(raw_tx)) => {
                repo::consume_auth_request(db, &sha256_bytes(raw_state), &sha256_bytes(raw_tx))
                    .await?
            }
            _ => None,
        };
        let mapped = if oidc_err == "access_denied" {
            "access_denied"
        } else {
            "oidc_failed"
        };
        let mobile_uri = consumed.as_ref().and_then(|r| r.mobile_redirect_uri.clone());
        return Ok(callback_error(
            db,
            mobile_uri,
            params.old_session_cookie,
            mapped,
            consumed.is_some(),
        )
        .await);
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

    let Some(auth_req) =
        repo::consume_auth_request(db, &sha256_bytes(raw_state), &sha256_bytes(raw_tx)).await?
    else {
        tracing::warn!("OIDC callback state/tx invalid or expired");
        return Ok(CallbackOutcome::RedirectError {
            code: "oidc_failed",
            clear_session: false,
        });
    };

    let mobile_flow = match (auth_req.mobile_redirect_uri, auth_req.mobile_code_challenge) {
        (Some(uri), Some(challenge)) => Some((uri, challenge)),
        _ => None,
    };
    let mobile_uri = mobile_flow.as_ref().map(|(uri, _)| uri.clone());

    let identity = match oidc
        .exchange_and_verify(code, &auth_req.pkce_verifier, &auth_req.nonce)
        .await
    {
        Ok(ident) => ident,
        Err(err) => {
            tracing::warn!(error = %err, "OIDC token exchange/verification failed");
            return Ok(
                callback_error(db, mobile_uri, params.old_session_cookie, "oidc_failed", true)
                    .await,
            );
        }
    };

    if !config.is_allowed(&identity.groups) {
        tracing::warn!(
            username = %identity.username,
            groups = ?identity.groups,
            "OIDC user denied by RIDGE_OIDC_ALLOWED_GROUPS"
        );
        return Ok(callback_error(
            db,
            mobile_uri,
            params.old_session_cookie,
            "access_denied",
            true,
        )
        .await);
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
        return Ok(callback_error(
            db,
            mobile_uri,
            params.old_session_cookie,
            "account_disabled",
            true,
        )
        .await);
    }

    if user.role == "admin"
        && let Some(hook) = on_admin_login
    {
        hook(user.id, user.username.clone()).await;
    }

    if let Some((redirect_uri, code_challenge)) = mobile_flow {
        let mobile_code = issue_mobile_auth_code(db, user.id, &code_challenge).await?;
        tracing::info!(
            user_id = %user.id,
            username = %user.username,
            role = %user.role,
            "Issued single-use mobile OIDC code"
        );
        return Ok(CallbackOutcome::MobileCompleted {
            redirect_uri,
            code: mobile_code,
        });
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
