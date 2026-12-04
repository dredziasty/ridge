use super::{
    cookies::{
        build_clear_cookie, build_cookie, check_csrf_headers, extract_cookie, is_request_secure,
        sanitize_return_to,
    },
    dto::{
        AuthStatusDto, BackchannelLogoutForm, CallbackQuery, LoginQuery, LogoutResponseDto,
        PeerUserDto, UserMapSettingsDto, UserProfileDto,
    },
    error::AuthError,
    middleware::AuthUser,
    service::{self, CallbackOutcome, CallbackParams, OIDC_TX_TTL_SECS, StartLoginOutcome},
    state::AuthState,
};
use crate::error::ApiError;
use axum::{
    Form, Json,
    extract::{Query, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::{IntoResponse, Redirect, Response},
};
use sqlx::PgPool;

impl From<AuthError> for ApiError {
    fn from(err: AuthError) -> Self {
        match err {
            AuthError::Unauthorized(msg) => Self::unauthorized("unauthorized", msg),
            AuthError::Forbidden(msg) => Self::forbidden("forbidden", msg),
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
    let raw_token = extract_cookie(&headers, auth.config.session_cookie_name());
    let profile = service::auth_status(&auth.db, &auth.config, raw_token.as_deref()).await?;

    Ok(Json(AuthStatusDto {
        authenticated: profile.is_some(),
        user: profile.map(UserProfileDto::from),
    }))
}

pub async fn login(
    State(auth): State<AuthState>,
    headers: HeaderMap,
    Query(query): Query<LoginQuery>,
) -> Result<Response, ApiError> {
    let return_to = sanitize_return_to(query.next.as_deref());
    match service::start_login(&auth.db, &auth.oidc, &return_to).await? {
        StartLoginOutcome::OidcUnavailable => {
            Ok(Redirect::temporary("/?auth_error=oidc_unavailable").into_response())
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
            Ok((resp_headers, Redirect::temporary(&started.auth_url)).into_response())
        }
    }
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
        CallbackOutcome::RedirectError(code) => {
            let mut h = HeaderMap::new();
            h.append(header::SET_COOKIE, clear_tx);
            Ok((h, Redirect::temporary(&format!("/?auth_error={code}"))).into_response())
        }
        CallbackOutcome::Completed(completed) => {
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
            Ok((resp_headers, Redirect::temporary(&target)).into_response())
        }
    }
}

pub async fn logout(
    State(auth): State<AuthState>,
    headers: HeaderMap,
) -> Result<Response, ApiError> {
    check_csrf_headers(&headers, &auth.config)?;
    let raw_token = extract_cookie(&headers, auth.config.session_cookie_name());
    let end_session_url = service::logout(&auth.db, &auth.oidc, raw_token.as_deref()).await?;

    let secure = is_request_secure(&headers, &auth.config);
    let clear_session = build_clear_cookie(auth.config.session_cookie_name(), secure, "/")?;

    let mut resp_headers = HeaderMap::new();
    resp_headers.append(header::SET_COOKIE, clear_session);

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
    service::backchannel_logout(&auth.db, &auth.oidc, &form.logout_token).await?;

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

pub async fn update_map_settings(
    State(db): State<PgPool>,
    user: AuthUser,
    Json(payload): Json<UserMapSettingsDto>,
) -> Result<StatusCode, ApiError> {
    service::update_map_settings(&db, user.id, payload).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn list_peer_users(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<PeerUserDto>>, ApiError> {
    let peers = service::list_peer_users(&db, user.id).await?;
    Ok(Json(peers.into_iter().map(PeerUserDto::from).collect()))
}
