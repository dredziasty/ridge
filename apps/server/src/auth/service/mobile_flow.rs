use super::{
    super::{
        config::AuthConfig,
        crypto::{
            constant_time_eq, generate_random_token, is_valid_pkce_challenge,
            is_valid_pkce_verifier, pkce_challenge, sha256_bytes,
        },
        error::AuthError,
        model::{CurrentUser, Role, UserProfile},
        oidc::OidcClient,
        repo::{self, InsertAuthRequestParams},
    },
    common::{OIDC_TX_TTL_SECS, StartLoginOutcome, StartedLogin, validate_login_issuer},
    session::load_map_settings,
};
use chrono::{DateTime, Duration, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub const MOBILE_CODE_TTL_SECS: i64 = 60;

pub struct MobileLoginStartParams<'a> {
    pub code_challenge: &'a str,
    pub redirect_uri: &'a str,
    pub iss: Option<&'a str>,
}

pub struct MobileExchangeParams<'a> {
    pub code: &'a str,
    pub code_verifier: &'a str,
    pub device_name: Option<&'a str>,
    pub fallback_user_agent: &'a str,
}

pub struct MobileSession {
    pub session_token: String,
    pub expires_at: DateTime<Utc>,
    pub profile: UserProfile,
}

pub fn validate_mobile_login_params(
    config: &AuthConfig,
    redirect_uri: &str,
    code_challenge: &str,
    iss: Option<&str>,
) -> Result<(), AuthError> {
    if !config.is_allowed_mobile_redirect_uri(redirect_uri) {
        tracing::warn!(
            redirect_uri,
            "Rejected mobile OIDC login with disallowed redirect_uri"
        );
        return Err(AuthError::InvalidRedirectUri);
    }
    if !is_valid_pkce_challenge(code_challenge) {
        return Err(AuthError::InvalidPkce(
            "Invalid PKCE S256 code_challenge parameter",
        ));
    }
    validate_login_issuer(config, iss)
}

pub async fn start_mobile_login(
    db: &PgPool,
    config: &AuthConfig,
    oidc: &OidcClient,
    params: MobileLoginStartParams<'_>,
) -> Result<StartLoginOutcome, AuthError> {
    validate_mobile_login_params(
        config,
        params.redirect_uri,
        params.code_challenge,
        params.iss,
    )?;

    let (state_token, state_hash) = generate_random_token()?;
    let (tx_token, tx_hash) = generate_random_token()?;
    let (nonce, _) = generate_random_token()?;
    let (pkce_verifier, _) = generate_random_token()?;
    let server_code_challenge = pkce_challenge(&pkce_verifier);

    let auth_url = match oidc
        .build_authorization_url(&state_token, &nonce, &server_code_challenge)
        .await
    {
        Ok(url) => url,
        Err(err) => {
            tracing::error!(error = %err, "Failed to initiate mobile OIDC login");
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
            return_to: "/",
            mobile_code_challenge: Some(params.code_challenge),
            mobile_redirect_uri: Some(params.redirect_uri),
            expires_at,
        },
    )
    .await?;

    Ok(StartLoginOutcome::Started(StartedLogin {
        auth_url,
        tx_token,
    }))
}

pub async fn issue_mobile_auth_code(
    db: &PgPool,
    user_id: Uuid,
    code_challenge: &str,
) -> Result<String, AuthError> {
    let (code, code_hash) = generate_random_token()?;
    let expires_at = Utc::now() + Duration::seconds(MOBILE_CODE_TTL_SECS);
    repo::insert_mobile_auth_code(db, &code_hash, user_id, code_challenge, expires_at).await?;
    Ok(code)
}

pub fn verify_pkce_s256(code_verifier: &str, expected_challenge: &str) -> Result<(), AuthError> {
    if !is_valid_pkce_verifier(code_verifier) {
        return Err(AuthError::Unauthorized("Invalid PKCE code_verifier"));
    }
    let computed = pkce_challenge(code_verifier);
    if !constant_time_eq(computed.as_bytes(), expected_challenge.as_bytes()) {
        return Err(AuthError::Unauthorized("PKCE verification failed"));
    }
    Ok(())
}

pub fn format_mobile_user_agent(device_name: Option<&str>, fallback: &str) -> String {
    let clean_device: Option<String> = device_name
        .map(|raw| {
            raw.chars()
                .filter(|c| !c.is_control())
                .collect::<String>()
                .trim()
                .to_string()
        })
        .filter(|s| !s.is_empty());

    if let Some(device) = clean_device {
        return format!("Ridge Mobile ({device})").chars().take(256).collect();
    }

    let clean_fallback: String = fallback
        .chars()
        .filter(|c| !c.is_control())
        .collect::<String>()
        .trim()
        .to_string();
    if !clean_fallback.is_empty() {
        return clean_fallback.chars().take(256).collect();
    }

    "Ridge Mobile".to_string()
}

pub async fn exchange_mobile_code(
    db: &PgPool,
    config: &AuthConfig,
    params: MobileExchangeParams<'_>,
) -> Result<MobileSession, AuthError> {
    if params.code.is_empty()
        || params.code.len() > 256
        || params.code.chars().any(char::is_control)
    {
        return Err(AuthError::Unauthorized(
            "Invalid or expired authorization code",
        ));
    }

    let code_hash = sha256_bytes(params.code);
    let Some(consumed) = repo::consume_mobile_auth_code(db, &code_hash).await? else {
        return Err(AuthError::Unauthorized(
            "Invalid or expired authorization code",
        ));
    };

    verify_pkce_s256(params.code_verifier, &consumed.code_challenge)?;

    let Some(user) = repo::find_user_by_id(db, consumed.user_id).await? else {
        return Err(AuthError::Unauthorized(
            "Invalid or expired authorization code",
        ));
    };
    if !user.is_active {
        return Err(AuthError::Forbidden("Account disabled"));
    }

    let (session_token, session_hash) = generate_random_token()?;
    let ttl_secs = config.session_ttl_secs();
    let expires_at = Utc::now() + Duration::seconds(ttl_secs);
    let user_agent = format_mobile_user_agent(params.device_name, params.fallback_user_agent);

    repo::create_session(db, user.id, &session_hash, &user_agent, expires_at).await?;
    let map_settings = load_map_settings(db, user.id).await?;

    tracing::info!(
        user_id = %user.id,
        username = %user.username,
        role = %user.role,
        "Mobile user exchanged authorization code for Bearer session"
    );

    Ok(MobileSession {
        session_token,
        expires_at,
        profile: UserProfile {
            user: CurrentUser {
                id: user.id,
                username: user.username,
                display_name: user.display_name,
                role: Role::from_db(&user.role),
            },
            map_settings,
        },
    })
}

#[cfg(test)]
#[path = "mobile_flow_tests.rs"]
mod tests;
