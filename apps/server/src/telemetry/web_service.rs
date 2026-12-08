use super::config::TelemetryConfig;
use super::metrics::{record_web_error, record_web_vital};
use super::web_dto::{
    WebTelemetryConfigDto, WebTelemetryEventBatchDto, WebTelemetryEventDto, WebVitalName,
};
use bytes::Bytes;
use std::collections::{HashMap, VecDeque};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use thiserror::Error;
use uuid::Uuid;

pub const MAX_WEB_TRACES_BODY_BYTES: usize = 256 * 1024;
pub const MAX_WEB_EVENTS_BODY_BYTES: usize = 32 * 1024;
const MAX_EVENTS_PER_BATCH: usize = 20;
const MAX_MESSAGE_CHARS: usize = 512;
const MAX_STACK_CHARS: usize = 1_500;
const MAX_CONTEXT_CHARS: usize = 128;
const RATE_LIMIT_WINDOW: Duration = Duration::from_secs(60);
const RATE_LIMIT_MAX_REQUESTS: usize = 60;
const RELAY_TIMEOUT: Duration = Duration::from_secs(5);

#[derive(Debug, Error)]
pub enum WebTelemetryError {
    #[error("Web telemetry is disabled")]
    Disabled,

    #[error("Rate limit exceeded")]
    RateLimited { retry_after_secs: u64 },

    #[error("Payload too large")]
    PayloadTooLarge,

    #[error("Invalid telemetry payload: {0}")]
    InvalidPayload(String),

    #[error("Unsupported content type")]
    UnsupportedContentType,

    #[error("Upstream telemetry collector error: {0}")]
    Upstream(String),
}

pub struct WebTelemetryService {
    enabled: bool,
    service_name: String,
    deployment_env: String,
    sample_ratio: f64,
    otlp_traces_url: Option<String>,
    otlp_headers: HashMap<String, String>,
    http_client: reqwest::Client,
    rate_limiter: Mutex<HashMap<Uuid, VecDeque<Instant>>>,
}

impl WebTelemetryService {
    pub fn from_config(config: &TelemetryConfig) -> Self {
        let http_client = reqwest::Client::builder()
            .timeout(RELAY_TIMEOUT)
            .build()
            .unwrap_or_else(|_| reqwest::Client::new());

        Self {
            enabled: config.web_telemetry_enabled,
            service_name: config.web_service_name.clone(),
            deployment_env: config.deployment_env.clone(),
            sample_ratio: config.web_sample_ratio,
            otlp_traces_url: config.otlp_traces_url(),
            otlp_headers: config.otlp_headers.clone(),
            http_client,
            rate_limiter: Mutex::new(HashMap::new()),
        }
    }

    pub fn client_config(&self) -> WebTelemetryConfigDto {
        WebTelemetryConfigDto {
            enabled: self.enabled,
            service_name: self.service_name.clone(),
            deployment_env: self.deployment_env.clone(),
            sample_ratio: self.sample_ratio,
            traces_relay_enabled: self.enabled && self.otlp_traces_url.is_some(),
        }
    }

    pub fn ingest_events(
        &self,
        user_id: Uuid,
        batch: WebTelemetryEventBatchDto,
    ) -> Result<usize, WebTelemetryError> {
        if !self.enabled {
            return Err(WebTelemetryError::Disabled);
        }
        self.check_rate_limit(user_id)?;

        if batch.events.is_empty() {
            return Ok(0);
        }
        if batch.events.len() > MAX_EVENTS_PER_BATCH {
            return Err(WebTelemetryError::InvalidPayload(format!(
                "Batch exceeds maximum of {MAX_EVENTS_PER_BATCH} events"
            )));
        }

        let mut accepted = 0usize;
        for event in batch.events {
            match event {
                WebTelemetryEventDto::Vital {
                    name,
                    value,
                    rating,
                    route,
                } => {
                    if !is_valid_vital_value(name, value) {
                        continue;
                    }
                    record_web_vital(name.as_str(), route.as_str(), rating.as_str(), value);
                    accepted += 1;
                }
                WebTelemetryEventDto::Error {
                    kind,
                    route,
                    message,
                    stack,
                    context,
                } => {
                    let clean_msg = sanitize_text(&message, MAX_MESSAGE_CHARS);
                    if clean_msg.is_empty() {
                        continue;
                    }
                    let clean_stack = stack.as_deref().map(|s| sanitize_text(s, MAX_STACK_CHARS));
                    let clean_ctx = context
                        .as_deref()
                        .map(|s| sanitize_text(s, MAX_CONTEXT_CHARS));

                    record_web_error(kind.as_str(), route.as_str());
                    tracing::warn!(
                        source = "web",
                        %user_id,
                        error_kind = kind.as_str(),
                        route = route.as_str(),
                        error_message = %clean_msg,
                        error_stack = clean_stack.as_deref().unwrap_or(""),
                        context = clean_ctx.as_deref().unwrap_or(""),
                        "Browser client error"
                    );
                    accepted += 1;
                }
            }
        }

        Ok(accepted)
    }

    pub async fn relay_traces(
        &self,
        user_id: Uuid,
        content_type: &str,
        body: Bytes,
    ) -> Result<(), WebTelemetryError> {
        if !self.enabled {
            return Err(WebTelemetryError::Disabled);
        }
        let Some(ref target_url) = self.otlp_traces_url else {
            return Err(WebTelemetryError::Disabled);
        };
        self.check_rate_limit(user_id)?;

        if body.is_empty() {
            return Ok(());
        }
        if body.len() > MAX_WEB_TRACES_BODY_BYTES {
            return Err(WebTelemetryError::PayloadTooLarge);
        }

        let mime = content_type
            .split(';')
            .next()
            .map(str::trim)
            .unwrap_or_default()
            .to_ascii_lowercase();
        let canonical_ct = match mime.as_str() {
            "application/json" => "application/json",
            "application/x-protobuf" => "application/x-protobuf",
            _ => return Err(WebTelemetryError::UnsupportedContentType),
        };

        let mut req = self
            .http_client
            .post(target_url)
            .header("content-type", canonical_ct)
            .body(body);

        for (k, v) in &self.otlp_headers {
            req = req.header(k, v);
        }

        let resp = req
            .send()
            .await
            .map_err(|err| WebTelemetryError::Upstream(err.to_string()))?;

        if !resp.status().is_success() {
            return Err(WebTelemetryError::Upstream(format!(
                "OTLP collector returned HTTP {}",
                resp.status()
            )));
        }

        Ok(())
    }

    fn check_rate_limit(&self, user_id: Uuid) -> Result<(), WebTelemetryError> {
        let now = Instant::now();
        let mut guard = self
            .rate_limiter
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());

        // Periodically prune stale buckets so memory stays bounded.
        if guard.len() > 256 {
            guard.retain(|_, q| {
                q.back()
                    .is_some_and(|ts| now.duration_since(*ts) < RATE_LIMIT_WINDOW)
            });
        }

        let queue = guard.entry(user_id).or_default();
        while queue
            .front()
            .is_some_and(|ts| now.duration_since(*ts) >= RATE_LIMIT_WINDOW)
        {
            queue.pop_front();
        }

        if queue.len() >= RATE_LIMIT_MAX_REQUESTS {
            let oldest = queue.front().copied().unwrap_or(now);
            let retry_after = RATE_LIMIT_WINDOW
                .saturating_sub(now.duration_since(oldest))
                .as_secs()
                .max(1);
            return Err(WebTelemetryError::RateLimited {
                retry_after_secs: retry_after,
            });
        }

        queue.push_back(now);
        Ok(())
    }
}

fn is_valid_vital_value(name: WebVitalName, value: f64) -> bool {
    if !value.is_finite() || value < 0.0 {
        return false;
    }
    match name {
        WebVitalName::CLS => value <= 100.0,
        _ => value <= 600_000.0,
    }
}

fn sanitize_text(raw: &str, max_chars: usize) -> String {
    raw.chars()
        .filter(|c| !c.is_control() || matches!(c, '\n' | '\t'))
        .take(max_chars)
        .collect::<String>()
        .trim()
        .to_string()
}

#[cfg(test)]
#[path = "web_service_tests.rs"]
mod tests;
