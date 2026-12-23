use super::{
    config::DEMO_SESSION_COOKIE_NAME,
    dto::{
        DemoConfigDto, DemoRoutingQueryDto, DemoSessionRequestDto, DemoSessionResponseDto,
        DemoTerrainRequestDto, DemoTerrainResponseDto,
    },
    error::DemoError,
    rate_limit::extract_client_ip,
    service::DemoService,
};
use crate::{
    auth::cookies::{build_cookie, extract_cookie},
    dem::DemSourceUsed,
    error::ApiError,
    routing::dto::RouteResponseDto,
    state::AppState,
};
use axum::{
    Extension, Json,
    extract::{ConnectInfo, FromRequestParts, Query, State},
    http::{HeaderMap, HeaderName, HeaderValue, header, request::Parts},
    response::IntoResponse,
};
use std::{
    convert::Infallible,
    net::{IpAddr, SocketAddr},
    sync::Arc,
};

const X_DEM_SOURCE_HEADER: HeaderName = HeaderName::from_static("x-dem-source");

pub struct MaybeConnectInfo(pub Option<SocketAddr>);

impl<S: Send + Sync> FromRequestParts<S> for MaybeConnectInfo {
    type Rejection = Infallible;

    async fn from_request_parts(parts: &mut Parts, _state: &S) -> Result<Self, Self::Rejection> {
        let addr = parts
            .extensions
            .get::<ConnectInfo<SocketAddr>>()
            .map(|ConnectInfo(addr)| *addr);
        Ok(Self(addr))
    }
}

impl From<DemoError> for ApiError {
    fn from(err: DemoError) -> Self {
        match err {
            DemoError::Disabled => Self::not_found("demo_disabled", "Demo mode is disabled"),
            DemoError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            DemoError::SessionRequired => {
                Self::unauthorized("demo_session_required", "Demo verification required")
            }
            DemoError::SessionInvalid => {
                Self::unauthorized("demo_session_invalid", "Invalid demo session")
            }
            DemoError::SessionExpired => {
                Self::unauthorized("demo_session_expired", "Demo session expired")
            }
            DemoError::TurnstileFailed => {
                Self::forbidden("turnstile_failed", "Bot verification failed")
            }
            DemoError::TurnstileUnavailable(msg) => {
                tracing::warn!(error = %msg, "Turnstile verification service error");
                Self::bad_gateway(
                    "turnstile_unavailable",
                    "Verification service temporarily unavailable",
                )
            }
            DemoError::RateLimited { retry_after_secs } => Self::too_many_requests(
                "demo_rate_limited",
                "Too many demo requests, please try again shortly",
                retry_after_secs,
            ),
            DemoError::ConcurrencyLimited { retry_after_secs } => Self::too_many_requests(
                "demo_busy",
                "Demo server is busy, please try again shortly",
                retry_after_secs,
            ),
            DemoError::Routing(err) => ApiError::from(err),
            DemoError::Route(err) => ApiError::from(err),
            DemoError::Internal(msg) => {
                tracing::error!(error = %msg, "Internal demo error");
                Self::internal()
            }
        }
    }
}

pub async fn get_config(
    Extension(demo): Extension<Arc<DemoService>>,
) -> Result<impl IntoResponse, ApiError> {
    let dto: DemoConfigDto = demo.public_config();
    Ok((no_store_headers(), Json(dto)))
}

pub async fn create_session(
    Extension(demo): Extension<Arc<DemoService>>,
    MaybeConnectInfo(peer_addr): MaybeConnectInfo,
    headers: HeaderMap,
    Json(payload): Json<DemoSessionRequestDto>,
) -> Result<impl IntoResponse, ApiError> {
    let client_ip = resolve_client_ip(&headers, peer_addr, demo.config().trust_proxy);
    let issued = demo
        .create_session(client_ip, &payload.turnstile_token)
        .await?;

    let secure = is_demo_request_secure(&headers, demo.config());
    let max_age = i64::try_from(issued.ttl_secs).unwrap_or(3600);
    let set_cookie = build_cookie(
        DEMO_SESSION_COOKIE_NAME,
        &issued.cookie_value,
        max_age,
        secure,
        "/",
    )
    .map_err(|err| DemoError::Internal(err.to_string()))?;

    let mut resp_headers = no_store_headers();
    resp_headers.append(header::SET_COOKIE, set_cookie);

    Ok((
        resp_headers,
        Json(DemoSessionResponseDto {
            expires_at: issued.claims.expires_at,
            expires_in_secs: issued.ttl_secs,
        }),
    ))
}

pub async fn demo_routing(
    State(state): State<AppState>,
    Extension(demo): Extension<Arc<DemoService>>,
    MaybeConnectInfo(peer_addr): MaybeConnectInfo,
    headers: HeaderMap,
    Query(query): Query<DemoRoutingQueryDto>,
) -> Result<impl IntoResponse, ApiError> {
    let raw_cookie = extract_cookie(&headers, DEMO_SESSION_COOKIE_NAME);
    let session = demo.verify_session(raw_cookie.as_deref())?;
    let client_ip = resolve_client_ip(&headers, peer_addr, demo.config().trust_proxy);

    let calc = demo
        .calculate_demo_route(&state.core, &state.dem, client_ip, &session, query)
        .await?;

    let dto = RouteResponseDto::from_parts(
        calc.route,
        calc.ascent_m,
        calc.elevation_profile,
        calc.dem_source,
    );
    Ok((no_store_headers(), Json(dto)))
}

pub async fn demo_terrain(
    State(state): State<AppState>,
    Extension(demo): Extension<Arc<DemoService>>,
    MaybeConnectInfo(peer_addr): MaybeConnectInfo,
    headers: HeaderMap,
    Json(payload): Json<DemoTerrainRequestDto>,
) -> Result<impl IntoResponse, ApiError> {
    let raw_cookie = extract_cookie(&headers, DEMO_SESSION_COOKIE_NAME);
    let session = demo.verify_session(raw_cookie.as_deref())?;
    let client_ip = resolve_client_ip(&headers, peer_addr, demo.config().trust_proxy);

    let terrain = demo
        .sample_demo_terrain(&state.db, &state.dem, client_ip, &session, payload)
        .await?;
    let dem_source = terrain.dem_source;
    let dto = DemoTerrainResponseDto::from(terrain);

    let mut resp_headers = no_store_headers();
    resp_headers.insert(X_DEM_SOURCE_HEADER, dem_source_header(dem_source));
    Ok((resp_headers, Json(dto)))
}

fn resolve_client_ip(
    headers: &HeaderMap,
    peer_addr: Option<SocketAddr>,
    trust_proxy: bool,
) -> IpAddr {
    let cf_ip = headers
        .get("cf-connecting-ip")
        .and_then(|v| v.to_str().ok());
    let xff = headers
        .get("x-forwarded-for")
        .and_then(|v| v.to_str().ok());
    extract_client_ip(cf_ip, xff, peer_addr.map(|s| s.ip()), trust_proxy)
}

fn is_demo_request_secure(headers: &HeaderMap, cfg: &super::config::DemoConfig) -> bool {
    if cfg.cookie_secure {
        return true;
    }
    if cfg.trust_proxy
        && let Some(proto) = headers
            .get("x-forwarded-proto")
            .and_then(|v| v.to_str().ok())
    {
        return proto
            .split(',')
            .next_back()
            .is_some_and(|p| p.trim().eq_ignore_ascii_case("https"));
    }
    false
}

fn no_store_headers() -> HeaderMap {
    let mut headers = HeaderMap::new();
    headers.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));
    headers.insert(header::PRAGMA, HeaderValue::from_static("no-cache"));
    headers
}

fn dem_source_header(src: DemSourceUsed) -> HeaderValue {
    HeaderValue::from_static(match src {
        DemSourceUsed::Gugik => "gugik",
        DemSourceUsed::Hybrid => "hybrid",
        DemSourceUsed::Terrarium => "terrarium",
    })
}
