use std::collections::HashMap;
use std::time::Duration;

const DEFAULT_SERVICE_NAME: &str = "ridge-server";
const DEFAULT_WEB_SERVICE_NAME: &str = "ridge-web";
const DEFAULT_DEPLOYMENT_ENV: &str = "development";
const DEFAULT_SAMPLE_RATIO: f64 = 1.0;
const DEFAULT_METRIC_EXPORT_INTERVAL_MS: u64 = 15_000;
const MIN_METRIC_EXPORT_INTERVAL_MS: u64 = 1_000;
const MAX_METRIC_EXPORT_INTERVAL_MS: u64 = 300_000;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogFormat {
    Pretty,
    Json,
}

#[derive(Debug, Clone)]
pub struct TelemetryConfig {
    pub log_format: LogFormat,
    pub otlp_endpoint: Option<String>,
    pub otlp_headers: HashMap<String, String>,
    pub service_name: String,
    pub deployment_env: String,
    pub trace_sample_ratio: f64,
    pub metric_export_interval: Duration,
    pub web_telemetry_enabled: bool,
    pub web_service_name: String,
    pub web_sample_ratio: f64,
}

impl TelemetryConfig {
    pub fn from_env() -> Self {
        Self::from_lookup(|key| std::env::var(key).ok())
    }

    pub(crate) fn from_lookup<F>(lookup: F) -> Self
    where
        F: Fn(&str) -> Option<String>,
    {
        let log_format = parse_log_format(lookup("RIDGE_LOG_FORMAT").as_deref());
        let otlp_endpoint = non_empty(lookup("OTEL_EXPORTER_OTLP_ENDPOINT"))
            .map(|url| url.trim_end_matches('/').to_string());
        let otlp_headers = parse_otlp_headers(lookup("OTEL_EXPORTER_OTLP_HEADERS").as_deref());

        let service_name = non_empty(lookup("OTEL_SERVICE_NAME"))
            .unwrap_or_else(|| DEFAULT_SERVICE_NAME.to_string());
        let deployment_env = non_empty(lookup("RIDGE_DEPLOYMENT_ENV"))
            .or_else(|| non_empty(lookup("DEPLOYMENT_ENV")))
            .unwrap_or_else(|| DEFAULT_DEPLOYMENT_ENV.to_string());

        let trace_sample_ratio = parse_ratio(
            lookup("OTEL_TRACES_SAMPLER_ARG")
                .or_else(|| lookup("RIDGE_OTEL_SAMPLE_RATIO"))
                .as_deref(),
            DEFAULT_SAMPLE_RATIO,
        );

        let interval_ms = parse_u64(
            lookup("OTEL_METRIC_EXPORT_INTERVAL_MS").as_deref(),
            DEFAULT_METRIC_EXPORT_INTERVAL_MS,
        )
        .clamp(MIN_METRIC_EXPORT_INTERVAL_MS, MAX_METRIC_EXPORT_INTERVAL_MS);

        let web_telemetry_enabled = parse_bool(lookup("RIDGE_WEB_TELEMETRY_ENABLED").as_deref());
        let web_service_name = non_empty(lookup("RIDGE_WEB_SERVICE_NAME"))
            .unwrap_or_else(|| DEFAULT_WEB_SERVICE_NAME.to_string());
        let web_sample_ratio = parse_ratio(
            lookup("RIDGE_WEB_OTEL_SAMPLE_RATIO").as_deref(),
            trace_sample_ratio,
        );

        Self {
            log_format,
            otlp_endpoint,
            otlp_headers,
            service_name,
            deployment_env,
            trace_sample_ratio,
            metric_export_interval: Duration::from_millis(interval_ms),
            web_telemetry_enabled,
            web_service_name,
            web_sample_ratio,
        }
    }

    pub fn otlp_traces_url(&self) -> Option<String> {
        self.otlp_endpoint
            .as_deref()
            .map(|base| join_signal_path(base, "/v1/traces"))
    }

    pub fn otlp_metrics_url(&self) -> Option<String> {
        self.otlp_endpoint
            .as_deref()
            .map(|base| join_signal_path(base, "/v1/metrics"))
    }
}

fn join_signal_path(base: &str, suffix: &str) -> String {
    let trimmed = base.trim_end_matches('/');
    if trimmed.ends_with(suffix) {
        trimmed.to_string()
    } else {
        format!("{trimmed}{suffix}")
    }
}

fn non_empty(val: Option<String>) -> Option<String> {
    val.map(|s| s.trim().to_string()).filter(|s| !s.is_empty())
}

fn parse_log_format(raw: Option<&str>) -> LogFormat {
    match raw.map(str::trim).map(str::to_ascii_lowercase).as_deref() {
        Some("json") => LogFormat::Json,
        _ => LogFormat::Pretty,
    }
}

fn parse_bool(raw: Option<&str>) -> bool {
    matches!(
        raw.map(str::trim).map(str::to_ascii_lowercase).as_deref(),
        Some("1" | "true" | "yes" | "on")
    )
}

fn parse_ratio(raw: Option<&str>, default: f64) -> f64 {
    raw.and_then(|s| s.trim().parse::<f64>().ok())
        .filter(|v| v.is_finite())
        .map(|v| v.clamp(0.0, 1.0))
        .unwrap_or(default)
}

fn parse_u64(raw: Option<&str>, default: u64) -> u64 {
    raw.and_then(|s| s.trim().parse::<u64>().ok())
        .unwrap_or(default)
}

fn parse_otlp_headers(raw: Option<&str>) -> HashMap<String, String> {
    let mut map = HashMap::new();
    let Some(text) = raw else {
        return map;
    };
    for pair in text.split(',') {
        let Some((k, v)) = pair.split_once('=') else {
            continue;
        };
        let key = k.trim();
        let val = v.trim();
        if !key.is_empty() && !val.is_empty() {
            map.insert(key.to_string(), val.to_string());
        }
    }
    map
}

#[cfg(test)]
#[path = "config_tests.rs"]
mod tests;
