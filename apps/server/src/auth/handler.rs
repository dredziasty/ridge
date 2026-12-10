use super::{
    cookies::{
        AuthTransport, build_clear_cookie, build_cookie, build_mobile_redirect_url,
        check_csrf_headers, extract_cookie, extract_session_token, is_request_secure,
        redirect_found, sanitize_return_to,
    },
    dto::{
        AuthStatusDto, BackchannelLogoutForm, CallbackQuery, LoginParams, LogoutResponseDto,
        PatchUserMapSettingsDto, PeerUserDto, UserMapSettingsDto, UserProfileDto,
    },
    error::AuthError,
    middleware::AuthUser,
    model::AuthLifecycleEvent,
    service::{self, CallbackOutcome, CallbackParams, OIDC_TX_TTL_SECS, StartLoginOutcome},
    state::AuthState,
};
use crate::error::ApiError;
use axum::{
    Form, Json,
    extract::{Query, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::{IntoResponse, Response},
};
use sqlx::PgPool;

impl From<AuthError> for ApiError {
    fn from(err: AuthError) -> Self {
        match err {
            AuthError::Unauthorized(msg) => Self::unauthorized("unauthorized", msg),
            AuthError::Forbidden(msg) => Self::forbidden("forbidden", msg),
            AuthError::InvalidIssuer => Self::bad_request("invalid_issuer", "Invalid OIDC issuer"),
            AuthError::InvalidRedirectUri => {
                Self::bad_request("invalid_redirect_uri", "Disallowed mobile redirect URI")
            }
            AuthError::InvalidPkce(msg) => Self::bad_request("invalid_pkce", msg),
            AuthError::Oidc(msg) => Self::bad_request("oidc_error", msg),
            AuthError::Internal(msg) => {
                tracing::error!(error = %msg, "Auth internal error");
                Self::internal()
            }
            AuthError::Storage(sql_err) => Self::from_db(sql_err, "auth"),
        }
    }
}

pub async fn auth_status(
    State(auth): State<AuthState>,
    headers: HeaderMap,
) -> Result<Json<AuthStatusDto>, ApiError> {
    let raw_token =
        extract_session_token(&headers, auth.config.session_cookie_name()).map(|(tok, _)| tok);
    let profile = service::auth_status(&auth.db, &auth.config, raw_token.as_deref()).await?;

    Ok(Json(AuthStatusDto {
        authenticated: profile.is_some(),
        user: profile.map(UserProfileDto::from),
    }))
}

async fn handle_login(
    auth: AuthState,
    headers: HeaderMap,
    params: LoginParams,
) -> Result<Response, ApiError> {
    let return_to = sanitize_return_to(params.next.as_deref());
    match service::start_login(
        &auth.db,
        &auth.config,
        &auth.oidc,
        &return_to,
        params.iss.as_deref(),
    )
    .await?
    {
        StartLoginOutcome::OidcUnavailable => {
            redirect_found("/?auth_error=oidc_unavailable", HeaderMap::new())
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

pub async fn login(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Query(params): Query<LoginParams>,
) -> Result<Response, ApiError> {
    handle_login(auth, headers, params).await
}

pub async fn login_post(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Form(params): Form<LoginParams>,
) -> Result<Response, ApiError> {
    handle_login(auth, headers, params).await
}

pub async fn callback(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Query(query): Query<CallbackQuery>,
) -> Result<Response, ApiError> {
    let secure = is_request_secure(&headers, &auth.config);
    let clear_tx = build_clear_cookie(auth.config.oidc_tx_cookie_name(), secure, "/")?;

    let tx_cookie = extract_cookie(&headers, auth.config.oidc_tx_cookie_name());
    let old_session = extract_cookie(&headers, auth.config.session_cookie_name());
    let user_agent = headers
        .get(header::USER_AGENT)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");

    let outcome = service::complete_callback(
        &auth.db,
        &auth.config,
        &auth.oidc,
        auth.on_admin_login.as_ref(),
        CallbackParams {
            code: query.code.as_deref(),
            state: query.state.as_deref(),
            oidc_error: query.error.as_deref(),
            tx_cookie: tx_cookie.as_deref(),
            old_session_cookie: old_session.as_deref(),
            user_agent,
        },
    )
    .await?;

    match outcome {
        CallbackOutcome::RedirectError {
            code,
            clear_session,
        } => {
            let mut h = HeaderMap::new();
            h.append(header::SET_COOKIE, clear_tx);
            if clear_session {
                let clear_session_cookie =
                    build_clear_cookie(auth.config.session_cookie_name(), secure, "/")?;
                h.append(header::SET_COOKIE, clear_session_cookie);
            }
            redirect_found(&format!("/?auth_error={code}"), h)
        }
        CallbackOutcome::MobileRedirectError { redirect_uri, code } => {
            let mut h = HeaderMap::new();
            h.append(header::SET_COOKIE, clear_tx);
            let target = build_mobile_redirect_url(&redirect_uri, "error", code)?;
            redirect_found(&target, h)
        }
        CallbackOutcome::MobileCompleted { redirect_uri, code } => {
            let mut h = HeaderMap::new();
            h.append(header::SET_COOKIE, clear_tx);
            let target = build_mobile_redirect_url(&redirect_uri, "code", &code)?;
            redirect_found(&target, h)
        }
        CallbackOutcome::Completed(completed) => {
            if let Some(hook) = auth.on_lifecycle.as_ref() {
                hook(AuthLifecycleEvent::UserLoggedIn);
            }
            let session_cookie = build_cookie(
                auth.config.session_cookie_name(),
                &completed.session_token,
                completed.ttl_secs,
                secure,
                "/",
            )?;

            let mut resp_headers = HeaderMap::new();
            resp_headers.append(header::SET_COOKIE, clear_tx);
            resp_headers.append(header::SET_COOKIE, session_cookie);

            let target = sanitize_return_to(Some(&completed.return_to));
            redirect_found(&target, resp_headers)
        }
    }
}

pub async fn logout(
    State(auth): State<AuthState>,
    headers: HeaderMap,
) -> Result<Response, ApiError> {
    let extracted = extract_session_token(&headers, auth.config.session_cookie_name());
    let is_bearer = matches!(extracted, Some((_, AuthTransport::Bearer)));
    if !is_bearer {
        check_csrf_headers(&headers, &auth.config)?;
    }

    let raw_token = extracted.map(|(tok, _)| tok);
    let end_session_url = service::logout(&auth.db, &auth.oidc, raw_token.as_deref()).await?;
    if let Some(hook) = auth.on_lifecycle.as_ref() {
        hook(AuthLifecycleEvent::UserLoggedOut);
    }

    let mut resp_headers = HeaderMap::new();
    if !is_bearer {
        let secure = is_request_secure(&headers, &auth.config);
        let clear_session = build_clear_cookie(auth.config.session_cookie_name(), secure, "/")?;
        resp_headers.append(header::SET_COOKIE, clear_session);
    }

    Ok((
        resp_headers,
        Json(LogoutResponseDto {
            ok: true,
            end_session_url,
        }),
    )
        .into_response())
}

pub async fn backchannel_logout(
    State(auth): State<AuthState>,
    Form(form): Form<BackchannelLogoutForm>,
) -> Result<Response, ApiError> {
    let user_id = service::backchannel_logout(&auth.db, &auth.oidc, &form.logout_token).await?;
    if let (Some(uid), Some(hook)) = (user_id, auth.on_lifecycle.as_ref()) {
        hook(AuthLifecycleEvent::BackchannelLogout { user_id: uid });
    }

    let mut headers = HeaderMap::new();
    headers.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));
    Ok((StatusCode::OK, headers).into_response())
}

pub async fn me(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<UserProfileDto>, ApiError> {
    let profile = service::get_user_profile(&db, &user).await?;
    Ok(Json(UserProfileDto::from(profile)))
}

fn extract_client_id(headers: &HeaderMap) -> Option<String> {
    let raw = headers.get("x-ridge-client-id")?.to_str().ok()?.trim();
    if raw.is_empty()
        || raw.len() > 64
        || !raw
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
    {
        return None;
    }
    Some(raw.to_string())
}

pub async fn update_map_settings(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    user: AuthUser,
    Json(payload): Json<UserMapSettingsDto>,
) -> Result<StatusCode, ApiError> {
    service::update_map_settings(&auth.db, user.id, payload).await?;
    if let Some(hook) = auth.on_lifecycle.as_ref() {
        hook(AuthLifecycleEvent::MapSettingsChanged {
            user_id: user.id,
            origin_client_id: extract_client_id(&headers),
        });
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn patch_map_settings(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    user: AuthUser,
    Json(payload): Json<PatchUserMapSettingsDto>,
) -> Result<Json<UserMapSettingsDto>, ApiError> {
    let updated = service::patch_map_settings(&auth.db, user.id, payload.into()).await?;
    if let Some(hook) = auth.on_lifecycle.as_ref() {
        hook(AuthLifecycleEvent::MapSettingsChanged {
            user_id: user.id,
            origin_client_id: extract_client_id(&headers),
        });
    }
    Ok(Json(updated))
}

pub async fn list_peer_users(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<PeerUserDto>>, ApiError> {
    let peers = service::list_peer_users(&db, user.id).await?;
    Ok(Json(peers.into_iter().map(PeerUserDto::from).collect()))
}

#[cfg(test)]
#[path = "handler_tests.rs"]
mod tests;
