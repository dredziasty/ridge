use super::super::config::TelemetryConfig;
use super::super::web_dto::{
    WebErrorKind, WebRouteBucket, WebTelemetryEventBatchDto, WebTelemetryEventDto, WebVitalName,
    WebVitalRating,
};
use super::*;
use std::collections::HashMap;

fn make_service(enabled: bool, endpoint: Option<&str>) -> WebTelemetryService {
    let mut map = HashMap::new();
    if enabled {
        map.insert("RIDGE_WEB_TELEMETRY_ENABLED".to_string(), "true".to_string());
    }
    if let Some(ep) = endpoint {
        map.insert("OTEL_EXPORTER_OTLP_ENDPOINT".to_string(), ep.to_string());
    }
    let cfg = TelemetryConfig::from_lookup(|k| map.get(k).cloned());
    WebTelemetryService::from_config(&cfg)
}

#[test]
fn client_config_reflects_enabled_and_relay_flags() {
    let disabled = make_service(false, None);
    let dto = disabled.client_config();
    assert!(!dto.enabled);
    assert!(!dto.traces_relay_enabled);

    let rum_only = make_service(true, None);
    let dto = rum_only.client_config();
    assert!(dto.enabled);
    assert!(!dto.traces_relay_enabled);

    let full = make_service(true, Some("http://otel-collector:4318"));
    let dto = full.client_config();
    assert!(dto.enabled);
    assert!(dto.traces_relay_enabled);
    assert_eq!(dto.service_name, "ridge-web");
}

#[test]
fn rejects_events_when_disabled() {
    let svc = make_service(false, None);
    let err = svc
        .ingest_events(
            Uuid::now_v7(),
            WebTelemetryEventBatchDto { events: vec![] },
        )
        .unwrap_err();
    assert!(matches!(err, WebTelemetryError::Disabled));
}

#[test]
fn accepts_valid_vitals_and_errors_and_drops_invalid_values() {
    let svc = make_service(true, None);
    let batch = WebTelemetryEventBatchDto {
        events: vec![
            WebTelemetryEventDto::Vital {
                name: WebVitalName::LCP,
                value: 1450.0,
                rating: WebVitalRating::Good,
                route: WebRouteBucket::Map,
            },
            WebTelemetryEventDto::Vital {
                name: WebVitalName::CLS,
                value: -1.0,
                rating: WebVitalRating::Poor,
                route: WebRouteBucket::Studio,
            },
            WebTelemetryEventDto::Error {
                kind: WebErrorKind::Wasm,
                route: WebRouteBucket::Studio,
                message: "  WASM out of memory \0 ".to_string(),
                stack: Some("at render()".to_string()),
                context: Some("preview".to_string()),
            },
        ],
    };

    let accepted = svc.ingest_events(Uuid::now_v7(), batch).unwrap();
    assert_eq!(accepted, 2);
}

#[test]
fn rejects_oversized_batch() {
    let svc = make_service(true, None);
    let events = (0..25)
        .map(|_| WebTelemetryEventDto::Vital {
            name: WebVitalName::FCP,
            value: 500.0,
            rating: WebVitalRating::Good,
            route: WebRouteBucket::Map,
        })
        .collect();

    let err = svc
        .ingest_events(Uuid::now_v7(), WebTelemetryEventBatchDto { events })
        .unwrap_err();
    assert!(matches!(err, WebTelemetryError::InvalidPayload(_)));
}

#[test]
fn enforces_per_user_rate_limit() {
    let svc = make_service(true, None);
    let user_id = Uuid::now_v7();
    for _ in 0..RATE_LIMIT_MAX_REQUESTS {
        svc.ingest_events(user_id, WebTelemetryEventBatchDto { events: vec![] })
            .unwrap();
    }
    let err = svc
        .ingest_events(user_id, WebTelemetryEventBatchDto { events: vec![] })
        .unwrap_err();
    assert!(matches!(err, WebTelemetryError::RateLimited { .. }));
}

#[tokio::test]
async fn relay_validates_content_type_and_size() {
    let svc = make_service(true, Some("http://127.0.0.1:4318"));
    let user = Uuid::now_v7();

    let bad_ct = svc
        .relay_traces(user, "text/plain", Bytes::from_static(b"{}"))
        .await
        .unwrap_err();
    assert!(matches!(bad_ct, WebTelemetryError::UnsupportedContentType));

    let too_big = svc
        .relay_traces(
            user,
            "application/json",
            Bytes::from(vec![b'a'; MAX_WEB_TRACES_BODY_BYTES + 1]),
        )
        .await
        .unwrap_err();
    assert!(matches!(too_big, WebTelemetryError::PayloadTooLarge));
}
