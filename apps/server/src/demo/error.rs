use crate::{routes::error::RouteError, routing::error::RoutingError};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum DemoError {
    #[error("Demo mode is disabled")]
    Disabled,

    #[error("Invalid demo request: {0}")]
    InvalidInput(String),

    #[error("Demo session cookie is required")]
    SessionRequired,

    #[error("Demo session cookie is invalid")]
    SessionInvalid,

    #[error("Demo session cookie has expired")]
    SessionExpired,

    #[error("Turnstile verification failed")]
    TurnstileFailed,

    #[error("Turnstile verification service unavailable: {0}")]
    TurnstileUnavailable(String),

    #[error("Demo rate limit exceeded")]
    RateLimited { retry_after_secs: u64 },

    #[error("Demo concurrency limit exceeded")]
    ConcurrencyLimited { retry_after_secs: u64 },

    #[error(transparent)]
    Routing(#[from] RoutingError),

    #[error(transparent)]
    Route(#[from] RouteError),

    #[error("Internal demo error: {0}")]
    Internal(String),
}
