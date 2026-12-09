use super::{
    dto::{
        BasemapProvider, CreateProviderDto, MapConfig, TileCacheStatsDto, TileQuery,
        ToggleProviderDto, UpdateProviderDto,
    },
    error::TileError,
    service,
    trails::{TrailTilesService, parse_pbf_y},
};
use crate::{
    error::ApiError,
    realtime::{ClientId, EVENT_TILE_CACHE_CHANGED, RealtimeHub},
    state::AppState,
};
use axum::{
    Extension, Json,
    extract::{Path, Query, State},
    http::{HeaderMap, HeaderName, HeaderValue, StatusCode, header},
    response::IntoResponse,
};
use ridge_cache::{CachePolicy, CacheStatus, TieredTileCache};
use sqlx::PgPool;
use std::sync::Arc;

impl From<TileError> for ApiError {
    fn from(err: TileError) -> Self {
        match err {
            TileError::NotFound => Self::not_found("provider_not_found", "Provider not found"),
            TileError::TrailsUnavailable => Self::not_found(
                "trails_unavailable",
                "Vector trails archive is not available",
            ),
            TileError::Forbidden(msg) => Self::forbidden("forbidden", msg),
            TileError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            TileError::Upstream { status, message } => {
                Self::upstream(status, "upstream_tile_error", message)
            }
            TileError::Http(msg) => {
                tracing::warn!(error = %msg, "Upstream tile HTTP error");
                Self::bad_gateway("upstream_tile_error", "Upstream tile service unavailable")
            }
            TileError::Cache(msg) => {
                tracing::error!(error = %msg, "Tile cache error");
                Self::internal()
            }
            TileError::Internal(msg) => {
                tracing::error!(error = %msg, "Internal tile error");
                Self::internal()
            }
            TileError::Storage(sql_err) => Self::from_db(sql_err, "tiles"),
        }
    }
}

const STALE_CACHE_CONTROL: &str =
    "private, max-age=120, stale-while-revalidate=604800, stale-if-error=604800";
const TRAILS_CACHE_CONTROL: &str = "private, max-age=604800";
const MAX_BROWSER_CACHE_AGE_SECS: u64 = 30 * 24 * 3600;
const X_CACHE_HEADER: HeaderName = HeaderName::from_static("x-cache");

fn etag_matches(if_none_match: &str, etag: &str) -> bool {
    let trimmed = if_none_match.trim();
    if trimmed == "*" {
        return true;
    }
    trimmed.split(',').any(|candidate| {
        let c = candidate.trim();
        let normalized = c.strip_prefix("W/").unwrap_or(c);
        normalized == etag
    })
}

fn cache_control_for(policy: CachePolicy, status: CacheStatus, remaining_ttl: u64) -> String {
    if status == CacheStatus::Stale {
        return STALE_CACHE_CONTROL.to_string();
    }
    let max_ttl = policy.ttl.as_secs().clamp(60, MAX_BROWSER_CACHE_AGE_SECS);
    let max_age = remaining_ttl.clamp(60, max_ttl);
    let swr = policy.stale_grace.as_secs().min(MAX_BROWSER_CACHE_AGE_SECS);
    format!("private, max-age={max_age}, stale-while-revalidate={swr}, stale-if-error={swr}")
}

pub async fn proxy_tile(
    State(state): State<AppState>,
    headers: HeaderMap,
    Query(q): Query<TileQuery>,
) -> Result<impl IntoResponse, ApiError> {
    let policy = service::policy_for_url(&state.tile_cache, &q.url);
    let lookup = service::fetch_tile(&state.core, &state.tile_cache, &q.url, q.foreground).await?;
    let age_secs = lookup.tile.age_secs();
    let remaining_ttl = lookup.tile.remaining_ttl_secs(policy.ttl);
    let cache_control = cache_control_for(policy, lookup.status, remaining_ttl);

    let if_none_match = headers
        .get(header::IF_NONE_MATCH)
        .and_then(|v| v.to_str().ok());

    if if_none_match.is_some_and(|inm| etag_matches(inm, &lookup.tile.etag)) {
        return Ok((
            StatusCode::NOT_MODIFIED,
            [
                (header::ETAG, lookup.tile.etag),
                (header::CACHE_CONTROL, cache_control),
                (header::AGE, age_secs.to_string()),
                (X_CACHE_HEADER, lookup.status.as_header_value().to_string()),
            ],
        )
            .into_response());
    }

    Ok((
        [
            (header::CONTENT_TYPE, lookup.tile.content_type),
            (header::ETAG, lookup.tile.etag),
            (header::CACHE_CONTROL, cache_control),
            (header::AGE, age_secs.to_string()),
            (X_CACHE_HEADER, lookup.status.as_header_value().to_string()),
        ],
        lookup.tile.data,
    )
        .into_response())
}

pub async fn cache_stats(
    State(cache): State<Arc<TieredTileCache>>,
) -> Result<Json<TileCacheStatsDto>, ApiError> {
    let stats = service::get_cache_stats(&cache).await?;
    Ok(Json(TileCacheStatsDto::from(stats)))
}

pub async fn clear_cache(
    State(cache): State<Arc<TieredTileCache>>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
) -> Result<StatusCode, ApiError> {
    service::clear_cache(&cache).await?;
    realtime.notify_admins_excluding(client_id.as_deref(), EVENT_TILE_CACHE_CHANGED);
    Ok(StatusCode::NO_CONTENT)
}

pub async fn get_trail_tile(
    Extension(trail_tiles): Extension<Arc<TrailTilesService>>,
    headers: HeaderMap,
    Path((z, x, y_pbf)): Path<(u8, u32, String)>,
) -> Result<impl IntoResponse, ApiError> {
    let y = parse_pbf_y(&y_pbf)?;
    let Some(tile) = trail_tiles.get_trail_tile(z, x, y).await? else {
        return Ok((
            StatusCode::NO_CONTENT,
            [(header::CACHE_CONTROL, TRAILS_CACHE_CONTROL)],
        )
            .into_response());
    };

    let if_none_match = headers
        .get(header::IF_NONE_MATCH)
        .and_then(|v| v.to_str().ok());

    if if_none_match.is_some_and(|inm| etag_matches(inm, &tile.etag)) {
        return Ok((
            StatusCode::NOT_MODIFIED,
            [
                (header::ETAG, tile.etag),
                (header::CACHE_CONTROL, TRAILS_CACHE_CONTROL.to_string()),
            ],
        )
            .into_response());
    }

    let mut resp_headers = HeaderMap::new();
    resp_headers.insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/x-protobuf"),
    );
    resp_headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static(TRAILS_CACHE_CONTROL),
    );
    if let Ok(etag_val) = HeaderValue::from_str(&tile.etag) {
        resp_headers.insert(header::ETAG, etag_val);
    }
    if tile.gzipped {
        resp_headers.insert(header::CONTENT_ENCODING, HeaderValue::from_static("gzip"));
        resp_headers.insert(header::VARY, HeaderValue::from_static("Accept-Encoding"));
    }

    Ok((StatusCode::OK, resp_headers, tile.bytes).into_response())
}

pub async fn get_providers(
    State(db): State<PgPool>,
    Extension(trail_tiles): Extension<Arc<TrailTilesService>>,
) -> Result<Json<MapConfig>, ApiError> {
    let config = service::get_map_config(&db, trail_tiles.tiles_url()).await?;
    Ok(Json(config))
}

pub async fn create_provider(
    State(state): State<AppState>,
    client_id: ClientId,
    Json(dto): Json<CreateProviderDto>,
) -> Result<StatusCode, ApiError> {
    service::create_provider(
        &state.db,
        &state.core,
        state.realtime.as_ref(),
        dto,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::CREATED)
}

pub async fn update_provider(
    State(state): State<AppState>,
    client_id: ClientId,
    Path(id): Path<String>,
    Json(dto): Json<UpdateProviderDto>,
) -> Result<Json<BasemapProvider>, ApiError> {
    let updated = service::update_provider(
        &state.db,
        &state.core,
        state.realtime.as_ref(),
        &id,
        dto,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(updated))
}

pub async fn toggle_provider(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    client_id: ClientId,
    Path(id): Path<String>,
    Json(dto): Json<ToggleProviderDto>,
) -> Result<StatusCode, ApiError> {
    service::toggle_provider(&db, realtime.as_ref(), &id, dto.enabled, client_id.as_deref())
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_provider(
    State(state): State<AppState>,
    client_id: ClientId,
    Path(id): Path<String>,
) -> Result<StatusCode, ApiError> {
    service::delete_provider(
        &state.db,
        &state.core,
        state.realtime.as_ref(),
        &id,
        client_id.as_deref(),
    )
    .await?;
    Ok(StatusCode::NO_CONTENT)
}
