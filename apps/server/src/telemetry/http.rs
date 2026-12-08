use super::metrics::{ActiveHttpRequestGuard, record_http_request};
use axum::{
    extract::{MatchedPath, Request},
    http::{HeaderName, HeaderValue},
    middleware::Next,
    response::Response,
};
use opentelemetry::global;
use opentelemetry::trace::TraceContextExt;
use opentelemetry_http::HeaderExtractor;
use std::sync::{Arc, Mutex};
use std::time::Instant;
use tracing::{Instrument, field::Empty};
use tracing_opentelemetry::OpenTelemetrySpanExt;
use uuid::Uuid;

const REQUEST_ID_HEADER: HeaderName = HeaderName::from_static("x-request-id");
const TRACE_ID_HEADER: HeaderName = HeaderName::from_static("x-trace-id");
const MAX_REQUEST_ID_LEN: usize = 64;

#[derive(Clone, Default)]
struct MatchedRouteSlot {
    route: Arc<Mutex<Option<String>>>,
}

impl MatchedRouteSlot {
    fn set(&self, route: String) {
        if let Ok(mut guard) = self.route.lock() {
            *guard = Some(route);
        }
    }

    fn take(&self) -> Option<String> {
        self.route.lock().ok().and_then(|mut g| g.take())
    }
}

/// Inner `route_layer` middleware that captures Axum's low-cardinality `MatchedPath`
/// and records it into both the active HTTP tracing span and the outer metrics slot.
pub async fn record_matched_route_middleware(req: Request, next: Next) -> Response {
    if let Some(matched) = req.extensions().get::<MatchedPath>() {
        let route = matched.as_str().to_string();
        let method = req.method().as_str();
        let span = tracing::Span::current();
        span.record("http.route", route.as_str());
        span.record("otel.name", format!("{method} {route}").as_str());

        if let Some(slot) = req.extensions().get::<MatchedRouteSlot>() {
            slot.set(route);
        }
    }
    next.run(req).await
}

/// Outer HTTP middleware that handles W3C trace propagation, request IDs, HTTP RED metrics,
/// structured completion logs, and `/health` trace exclusion.
pub async fn http_telemetry_middleware(mut req: Request, next: Next) -> Response {
    let path = req.uri().path().to_string();
    let method = req.method().as_str().to_string();
    let request_id = extract_or_generate_request_id(&req);

    // Exclude readiness/liveness probes from OpenTelemetry traces and INFO logs.
    if path == "/health" {
        let started = Instant::now();
        let mut resp = next.run(req).await;
        attach_header(&mut resp, REQUEST_ID_HEADER, &request_id);
        tracing::trace!(
            method = %method,
            path = %path,
            status = resp.status().as_u16(),
            duration_ms = started.elapsed().as_millis() as u64,
            "Health check"
        );
        return resp;
    }

    let route_slot = MatchedRouteSlot::default();
    req.extensions_mut().insert(route_slot.clone());

    let parent_cx = global::get_text_map_propagator(|propagator| {
        propagator.extract(&HeaderExtractor(req.headers()))
    });

    let span = tracing::info_span!(
        "http_request",
        "otel.name" = Empty,
        "otel.kind" = "server",
        "http.request.method" = %method,
        "http.route" = Empty,
        "url.path" = %path,
        request_id = %request_id,
        "http.response.status_code" = Empty,
        "otel.status_code" = Empty,
        "user.id" = Empty,
    );
    let _ = span.set_parent(parent_cx);

    let _active_guard = ActiveHttpRequestGuard::enter(&method);
    let started = Instant::now();

    let mut resp = next.run(req).instrument(span.clone()).await;

    let elapsed = started.elapsed();
    let duration_secs = elapsed.as_secs_f64();
    let duration_ms = elapsed.as_millis() as u64;
    let status = resp.status().as_u16();
    let route = route_slot.take().unwrap_or_else(|| "unmatched".to_string());

    span.record("http.route", route.as_str());
    span.record("otel.name", format!("{method} {route}").as_str());
    span.record("http.response.status_code", i64::from(status));
    if status >= 500 {
        span.record("otel.status_code", "ERROR");
    }

    attach_header(&mut resp, REQUEST_ID_HEADER, &request_id);
    let otel_cx = span.context();
    let span_ctx = otel_cx.span().span_context().clone();
    if span_ctx.is_valid() {
        attach_header(&mut resp, TRACE_ID_HEADER, &span_ctx.trace_id().to_string());
    }

    record_http_request(&method, &route, status, duration_secs);

    span.in_scope(|| {
        if status >= 500 {
            tracing::error!(
                method = %method,
                route = %route,
                status,
                duration_ms,
                request_id = %request_id,
                "HTTP request failed"
            );
        } else if status >= 400 {
            tracing::warn!(
                method = %method,
                route = %route,
                status,
                duration_ms,
                request_id = %request_id,
                "HTTP client error"
            );
        } else if route.starts_with("/tiles") {
            tracing::debug!(
                method = %method,
                route = %route,
                status,
                duration_ms,
                request_id = %request_id,
                "HTTP tile request"
            );
        } else {
            tracing::info!(
                method = %method,
                route = %route,
                status,
                duration_ms,
                request_id = %request_id,
                "HTTP request completed"
            );
        }
    });

    resp
}

fn extract_or_generate_request_id(req: &Request) -> String {
    if let Some(raw) = req
        .headers()
        .get(&REQUEST_ID_HEADER)
        .and_then(|v| v.to_str().ok())
    {
        let trimmed = raw.trim();
        if !trimmed.is_empty()
            && trimmed.len() <= MAX_REQUEST_ID_LEN
            && trimmed
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.'))
        {
            return trimmed.to_string();
        }
    }
    Uuid::now_v7().to_string()
}

fn attach_header(resp: &mut Response, name: HeaderName, value: &str) {
    if let Ok(header_val) = HeaderValue::from_str(value) {
        resp.headers_mut().insert(name, header_val);
    }
}

#[cfg(test)]
#[path = "http_tests.rs"]
mod tests;
