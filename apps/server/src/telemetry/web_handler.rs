use super::web_dto::{WebTelemetryConfigDto, WebTelemetryEventBatchDto};
use super::web_service::{
    MAX_WEB_EVENTS_BODY_BYTES, MAX_WEB_TRACES_BODY_BYTES, WebTelemetryError, WebTelemetryService,
};
use crate::auth::AuthUser;
use crate::error::ApiError;
use axum::{
    Json, Router,
    body::Bytes,
    extract::{DefaultBodyLimit, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::IntoResponse,
    routing::{get, post},
};
use std::sync::Arc;

impl From<WebTelemetryError> for ApiError {
    fn from(err: WebTelemetryError) -> Self {
        match err {
            WebTelemetryError::Disabled => {
                Self::not_found("telemetry_disabled", "Web telemetry is disabled")
            }
            WebTelemetryError::RateLimited { retry_after_secs } => Self::too_many_requests(
                "telemetry_rate_limited",
                "Too many telemetry requests",
                retry_after_secs,
            ),
            WebTelemetryError::PayloadTooLarge => {
                Self::new(StatusCode::PAYLOAD_TOO_LARGE, "payload_too_large", "Telemetry payload too large")
            }
            WebTelemetryError::InvalidPayload(msg) => Self::bad_request("invalid_telemetry", msg),
            WebTelemetryError::UnsupportedContentType => Self::new(
                StatusCode::UNSUPPORTED_MEDIA_TYPE,
                "unsupported_media_type",
                "Expected application/json or application/x-protobuf",
            ),
            WebTelemetryError::Upstream(err) => {
                tracing::warn!(error = %err, "Failed to relay browser OTLP traces");
                Self::bad_gateway("telemetry_upstream_error", "Telemetry collector unavailable")
            }
        }
    }
}

pub fn public_router<S>(service: Arc<WebTelemetryService>) -> Router<S>
where
    S: Clone + Send + Sync + 'static,
{
    Router::new()
        .route("/telemetry/config", get(get_config))
        .with_state(service)
}

pub fn authenticated_router<S>(service: Arc<WebTelemetryService>) -> Router<S>
where
    S: Clone + Send + Sync + 'static,
{
    let traces = Router::new()
        .route("/telemetry/v1/traces", post(relay_traces))
        .layer(DefaultBodyLimit::max(MAX_WEB_TRACES_BODY_BYTES));

    let events = Router::new()
        .route("/telemetry/events", post(ingest_events))
        .layer(DefaultBodyLimit::max(MAX_WEB_EVENTS_BODY_BYTES));

    traces.merge(events).with_state(service)
}

async fn get_config(State(service): State<Arc<WebTelemetryService>>) -> impl IntoResponse {
    let config: WebTelemetryConfigDto = service.client_config();
    (
        [(header::CACHE_CONTROL, HeaderValue::from_static("no-store"))],
        Json(config),
    )
}

async fn ingest_events(
    user: AuthUser,
    State(service): State<Arc<WebTelemetryService>>,
    Json(batch): Json<WebTelemetryEventBatchDto>,
) -> Result<StatusCode, ApiError> {
    service.ingest_events(user.id, batch)?;
    Ok(StatusCode::NO_CONTENT)
}

async fn relay_traces(
    user: AuthUser,
    State(service): State<Arc<WebTelemetryService>>,
    headers: HeaderMap,
    body: Bytes,
) -> Result<StatusCode, ApiError> {
    let content_type = headers
        .get(header::CONTENT_TYPE)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    service.relay_traces(user.id, content_type, body).await?;
    Ok(StatusCode::NO_CONTENT)
}

#[cfg(test)]
#[path = "web_handler_tests.rs"]
mod tests;
