use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize)]
pub struct WebTelemetryConfigDto {
    pub enabled: bool,
    pub service_name: String,
    pub deployment_env: String,
    pub sample_ratio: f64,
    pub traces_relay_enabled: bool,
}

#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum WebRouteBucket {
    Map,
    Studio,
    Admin,
    Auth,
    Other,
}

impl WebRouteBucket {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Map => "map",
            Self::Studio => "studio",
            Self::Admin => "admin",
            Self::Auth => "auth",
            Self::Other => "other",
        }
    }
}

#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
pub enum WebVitalName {
    LCP,
    INP,
    CLS,
    FCP,
    TTFB,
}

impl WebVitalName {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::LCP => "LCP",
            Self::INP => "INP",
            Self::CLS => "CLS",
            Self::FCP => "FCP",
            Self::TTFB => "TTFB",
        }
    }
}

#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum WebVitalRating {
    Good,
    NeedsImprovement,
    Poor,
}

impl WebVitalRating {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Good => "good",
            Self::NeedsImprovement => "needs-improvement",
            Self::Poor => "poor",
        }
    }
}

#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum WebErrorKind {
    Error,
    UnhandledRejection,
    Wasm,
}

impl WebErrorKind {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Error => "error",
            Self::UnhandledRejection => "unhandledrejection",
            Self::Wasm => "wasm",
        }
    }
}

#[derive(Debug, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum WebTelemetryEventDto {
    Vital {
        name: WebVitalName,
        value: f64,
        rating: WebVitalRating,
        route: WebRouteBucket,
    },
    Error {
        kind: WebErrorKind,
        route: WebRouteBucket,
        message: String,
        #[serde(default)]
        stack: Option<String>,
        #[serde(default)]
        context: Option<String>,
    },
}

#[derive(Debug, Deserialize)]
pub struct WebTelemetryEventBatchDto {
    pub events: Vec<WebTelemetryEventDto>,
}
