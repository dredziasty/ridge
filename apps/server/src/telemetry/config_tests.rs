use super::*;
use std::collections::HashMap;

fn cfg_from(pairs: &[(&str, &str)]) -> TelemetryConfig {
    let map: HashMap<String, String> = pairs
        .iter()
        .map(|(k, v)| ((*k).to_string(), (*v).to_string()))
        .collect();
    TelemetryConfig::from_lookup(|key| map.get(key).cloned())
}

#[test]
fn defaults_are_opt_in_and_safe() {
    let cfg = cfg_from(&[]);
    assert_eq!(cfg.log_format, LogFormat::Pretty);
    assert_eq!(cfg.otlp_endpoint, None);
    assert_eq!(cfg.otlp_traces_url(), None);
    assert_eq!(cfg.otlp_metrics_url(), None);
    assert_eq!(cfg.service_name, "ridge-server");
    assert_eq!(cfg.deployment_env, "development");
    assert!((cfg.trace_sample_ratio - 1.0).abs() < f64::EPSILON);
    assert_eq!(cfg.metric_export_interval, Duration::from_secs(15));
    assert!(!cfg.web_telemetry_enabled);
    assert_eq!(cfg.web_service_name, "ridge-web");
    assert!((cfg.web_sample_ratio - 1.0).abs() < f64::EPSILON);
}

#[test]
fn parses_json_format_and_otlp_urls() {
    let cfg = cfg_from(&[
        ("RIDGE_LOG_FORMAT", "JSON"),
        ("OTEL_EXPORTER_OTLP_ENDPOINT", "http://otel-collector:4318/"),
        ("OTEL_SERVICE_NAME", "ridge-api"),
        ("RIDGE_DEPLOYMENT_ENV", "production"),
        ("OTEL_TRACES_SAMPLER_ARG", "0.25"),
        ("OTEL_METRIC_EXPORT_INTERVAL_MS", "30000"),
        ("OTEL_EXPORTER_OTLP_HEADERS", "x-api-key=abc, tenant = ops"),
        ("RIDGE_WEB_TELEMETRY_ENABLED", "true"),
        ("RIDGE_WEB_SERVICE_NAME", "ridge-frontend"),
        ("RIDGE_WEB_OTEL_SAMPLE_RATIO", "0.5"),
    ]);

    assert_eq!(cfg.log_format, LogFormat::Json);
    assert_eq!(
        cfg.otlp_endpoint.as_deref(),
        Some("http://otel-collector:4318")
    );
    assert_eq!(
        cfg.otlp_traces_url().as_deref(),
        Some("http://otel-collector:4318/v1/traces")
    );
    assert_eq!(
        cfg.otlp_metrics_url().as_deref(),
        Some("http://otel-collector:4318/v1/metrics")
    );
    assert_eq!(cfg.service_name, "ridge-api");
    assert_eq!(cfg.deployment_env, "production");
    assert!((cfg.trace_sample_ratio - 0.25).abs() < f64::EPSILON);
    assert_eq!(cfg.metric_export_interval, Duration::from_secs(30));
    assert_eq!(
        cfg.otlp_headers.get("x-api-key").map(String::as_str),
        Some("abc")
    );
    assert_eq!(
        cfg.otlp_headers.get("tenant").map(String::as_str),
        Some("ops")
    );
    assert!(cfg.web_telemetry_enabled);
    assert_eq!(cfg.web_service_name, "ridge-frontend");
    assert!((cfg.web_sample_ratio - 0.5).abs() < f64::EPSILON);
}

#[test]
fn clamps_ratios_and_intervals_and_handles_empty_endpoint() {
    let cfg = cfg_from(&[
        ("OTEL_EXPORTER_OTLP_ENDPOINT", "   "),
        ("OTEL_TRACES_SAMPLER_ARG", "2.5"),
        ("OTEL_METRIC_EXPORT_INTERVAL_MS", "10"),
        ("RIDGE_WEB_OTEL_SAMPLE_RATIO", "-1.0"),
    ]);

    assert_eq!(cfg.otlp_endpoint, None);
    assert!((cfg.trace_sample_ratio - 1.0).abs() < f64::EPSILON);
    assert_eq!(cfg.metric_export_interval, Duration::from_secs(1));
    assert!((cfg.web_sample_ratio - 0.0).abs() < f64::EPSILON);
}

#[test]
fn preserves_existing_signal_path_suffix() {
    let cfg = cfg_from(&[(
        "OTEL_EXPORTER_OTLP_ENDPOINT",
        "http://otel-collector:4318/v1/traces",
    )]);
    assert_eq!(
        cfg.otlp_traces_url().as_deref(),
        Some("http://otel-collector:4318/v1/traces")
    );
}
