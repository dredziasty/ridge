use super::{http_telemetry_middleware, record_matched_route_middleware};
use axum::{
    Router,
    body::Body,
    http::{Request, StatusCode},
    middleware,
    routing::get,
};
use opentelemetry::global;
use opentelemetry::trace::TracerProvider as _;
use opentelemetry_sdk::{propagation::TraceContextPropagator, trace::SdkTracerProvider};
use tower::ServiceExt;
use tracing_subscriber::layer::SubscriberExt;

fn test_router() -> Router {
    Router::new()
        .route("/health", get(|| async { StatusCode::OK }))
        .route("/routes/{id}", get(|| async { StatusCode::OK }))
        .route_layer(middleware::from_fn(record_matched_route_middleware))
        .layer(middleware::from_fn(http_telemetry_middleware))
}

#[tokio::test]
async fn generates_and_preserves_request_id_header() {
    let app = test_router();

    let resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/routes/12345")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::OK);
    let generated = resp
        .headers()
        .get("x-request-id")
        .and_then(|v| v.to_str().ok())
        .expect("x-request-id generated");
    assert!(!generated.is_empty());

    let resp_custom = app
        .oneshot(
            Request::builder()
                .uri("/routes/12345")
                .header("x-request-id", "req-abc_123")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(
        resp_custom
            .headers()
            .get("x-request-id")
            .and_then(|v| v.to_str().ok()),
        Some("req-abc_123")
    );
}

#[tokio::test]
async fn rejects_invalid_request_id_and_generates_fresh_one() {
    let app = test_router();
    let resp = app
        .oneshot(
            Request::builder()
                .uri("/routes/12345")
                .header("x-request-id", "bad value with spaces!")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    let header = resp
        .headers()
        .get("x-request-id")
        .and_then(|v| v.to_str().ok())
        .unwrap();
    assert_ne!(header, "bad value with spaces!");
}

#[tokio::test]
async fn handles_unmatched_404_and_health_exclusion() {
    let app = test_router();

    let not_found = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/does-not-exist")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(not_found.status(), StatusCode::NOT_FOUND);
    assert!(not_found.headers().get("x-request-id").is_some());

    let health = app
        .oneshot(
            Request::builder()
                .uri("/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(health.status(), StatusCode::OK);
    assert!(health.headers().get("x-trace-id").is_none());
}

#[tokio::test]
async fn propagates_w3c_traceparent_into_response_trace_id() {
    global::set_text_map_propagator(TraceContextPropagator::new());
    let provider = SdkTracerProvider::builder().build();
    let tracer = provider.tracer("http-test");
    let subscriber =
        tracing_subscriber::registry().with(tracing_opentelemetry::layer().with_tracer(tracer));
    let _guard = tracing::subscriber::set_default(subscriber);

    let trace_id = "4bf92f3577b34da6a3ce929d0e0e4736";
    let traceparent = format!("00-{trace_id}-00f067aa0ba902b7-01");

    let app = test_router();
    let resp = app
        .oneshot(
            Request::builder()
                .uri("/routes/abc")
                .header("traceparent", traceparent)
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(resp.status(), StatusCode::OK);
    assert_eq!(
        resp.headers()
            .get("x-trace-id")
            .and_then(|v| v.to_str().ok()),
        Some(trace_id)
    );

    let _ = provider.shutdown();
}
