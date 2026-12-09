use super::{
    cookies::{build_cookie, build_mobile_redirect_url, is_request_secure, redirect_found},
    dto::{MobileExchangeRequestDto, MobileLoginQuery, MobileSessionResponseDto, UserProfileDto},
    model::AuthLifecycleEvent,
    service::{
        self, MobileExchangeParams, MobileLoginStartParams, OIDC_TX_TTL_SECS, StartLoginOutcome,
    },
    state::AuthState,
};
use crate::error::ApiError;
use axum::{
    Json,
    extract::{Query, State},
    http::{HeaderMap, header},
    response::Response,
};

pub async fn mobile_login(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Query(query): Query<MobileLoginQuery>,
) -> Result<Response, ApiError> {
    let outcome = service::start_mobile_login(
        &auth.db,
        &auth.config,
        &auth.oidc,
        MobileLoginStartParams {
            code_challenge: &query.code_challenge,
            redirect_uri: &query.redirect_uri,
            iss: query.iss.as_deref(),
        },
    )
    .await?;

    match outcome {
        StartLoginOutcome::OidcUnavailable => {
            let target =
                build_mobile_redirect_url(&query.redirect_uri, "error", "oidc_unavailable")?;
            redirect_found(&target, HeaderMap::new())
        }
        StartLoginOutcome::Started(started) => {
            let secure = is_request_secure(&headers, &auth.config);
            let tx_cookie = build_cookie(
                auth.config.oidc_tx_cookie_name(),
                &started.tx_token,
                OIDC_TX_TTL_SECS,
                secure,
                "/",
            )?;

            let mut resp_headers = HeaderMap::new();
            resp_headers.append(header::SET_COOKIE, tx_cookie);
            redirect_found(&started.auth_url, resp_headers)
        }
    }
}

pub async fn mobile_exchange(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Json(payload): Json<MobileExchangeRequestDto>,
) -> Result<Json<MobileSessionResponseDto>, ApiError> {
    let fallback_ua = headers
        .get(header::USER_AGENT)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");

    let session = service::exchange_mobile_code(
        &auth.db,
        &auth.config,
        MobileExchangeParams {
            code: &payload.code,
            code_verifier: &payload.code_verifier,
            device_name: payload.device_name.as_deref(),
            fallback_user_agent: fallback_ua,
        },
    )
    .await?;

    if let Some(hook) = auth.on_lifecycle.as_ref() {
        hook(AuthLifecycleEvent::UserLoggedIn);
    }

    Ok(Json(MobileSessionResponseDto {
        session_token: session.session_token,
        expires_at: session.expires_at.to_rfc3339(),
        user: UserProfileDto::from(session.profile),
    }))
}
