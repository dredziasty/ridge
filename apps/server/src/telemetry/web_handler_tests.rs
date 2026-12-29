use super::{authenticated_router, public_router};
use crate::auth::{CurrentUser, model::Role};
use crate::telemetry::{
    TelemetryConfig, WebTelemetryService,
    web_service::{MAX_WEB_EVENTS_BODY_BYTES, MAX_WEB_TRACES_BODY_BYTES},
};
use axum::{
    Extension,
    body::Body,
    http::{Method, Request, StatusCode, header},
};
use std::collections::HashMap;
use std::sync::Arc;
use tower::ServiceExt;
use uuid::Uuid;

fn make_service(enabled: bool) -> Arc<WebTelemetryService> {
    let mut map = HashMap::new();
    if enabled {
        map.insert("RIDGE_WEB_TELEMETRY_ENABLED".to_string(), "true".to_string());
        map.insert(
            "OTEL_EXPORTER_OTLP_ENDPOINT".to_string(),
            "http://127.0.0.1:4318".to_string(),
        );
    }
    let cfg = TelemetryConfig::from_lookup(|k| map.get(k).cloned());
    Arc::new(WebTelemetryService::from_config(&cfg))
}

#[tokio::test]
async fn public_router_only_exposes_read_only_config_and_never_accepts_ingestion() {
    let svc = make_service(true);
    let app = public_router::<()>(svc);

    let cfg_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::GET)
                .uri("/telemetry/config")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(cfg_resp.status(), StatusCode::OK);
    assert_eq!(
        cfg_resp.headers().get(header::CACHE_CONTROL).unwrap(),
        "no-store"
    );

    // Public router must not expose POST ingestion endpoints.
    for (uri, ct, body) in [
        ("/telemetry/events", "application/json", r#"{"events":[]}"#),
        ("/telemetry/v1/traces", "application/json", "{}"),
    ] {
        let resp = app
            .clone()
            .oneshot(
                Request::builder()
                    .method(Method::POST)
                    .uri(uri)
                    .header(header::CONTENT_TYPE, ct)
                    .body(Body::from(body))
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_eq!(
            resp.status(),
            StatusCode::NOT_FOUND,
            "public_router must not serve POST {uri}"
        );
    }
}

#[tokio::test]
async fn authenticated_router_enforces_body_limits_and_auth_user_extractor() {
    let svc = make_service(true);
    let app = authenticated_router::<()>(svc);

    // Without CurrentUser extension (unauthenticated), ingestion returns 401.
    let unauth_events = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/telemetry/events")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(r#"{"events":[]}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(unauth_events.status(), StatusCode::UNAUTHORIZED);

    let unauth_traces = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/telemetry/v1/traces")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from("{}"))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(unauth_traces.status(), StatusCode::UNAUTHORIZED);

    // With CurrentUser extension, oversized payloads hit DefaultBodyLimit -> 413.
    let authed_app = app.layer(Extension(CurrentUser {
        id: Uuid::now_v7(),
        username: "tester".into(),
        display_name: "Tester".into(),
        role: Role::User,
    }));

    let big_events = authed_app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/telemetry/events")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(" ".repeat(MAX_WEB_EVENTS_BODY_BYTES + 64)))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(big_events.status(), StatusCode::PAYLOAD_TOO_LARGE);

    let big_traces = authed_app
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/telemetry/v1/traces")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(" ".repeat(MAX_WEB_TRACES_BODY_BYTES + 64)))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(big_traces.status(), StatusCode::PAYLOAD_TOO_LARGE);
}
