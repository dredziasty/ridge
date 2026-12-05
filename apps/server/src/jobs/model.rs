use serde_json::Value;
use std::future::Future;
use std::pin::Pin;
use uuid::Uuid;

pub type JobFuture<'a> =
    Pin<Box<dyn Future<Output = Result<Option<Value>, JobExecutionError>> + Send + 'a>>;

#[derive(Debug, Clone)]
pub struct JobConfig {
    pub workers: usize,
    pub stale_lock_secs: i64,
    pub retention_days: i64,
}

impl Default for JobConfig {
    fn default() -> Self {
        Self {
            workers: 3,
            stale_lock_secs: 300,
            retention_days: 14,
        }
    }
}

impl JobConfig {
    pub fn from_env() -> Self {
        let workers = std::env::var("RIDGE_JOB_WORKERS")
            .ok()
            .and_then(|v| v.trim().parse::<usize>().ok())
            .unwrap_or(3)
            .clamp(1, 16);

        let stale_lock_secs = std::env::var("RIDGE_JOB_STALE_LOCK_SECS")
            .ok()
            .and_then(|v| v.trim().parse::<i64>().ok())
            .unwrap_or(300)
            .clamp(30, 3600);

        Self {
            workers,
            stale_lock_secs,
            retention_days: 14,
        }
    }
}

#[derive(Debug, Clone)]
pub struct ClaimedJob {
    pub id: Uuid,
    pub kind: String,
    pub payload: Value,
    pub attempts: i16,
    pub max_attempts: i16,
}

impl ClaimedJob {
    pub fn has_retries_left(&self) -> bool {
        self.attempts < self.max_attempts
    }
}

#[derive(Debug, Clone)]
pub struct EnqueueJobRequest {
    pub kind: String,
    pub payload: Value,
    pub priority: i16,
    pub max_attempts: i16,
    pub created_by: Option<Uuid>,
    pub dedupe_key: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum JobExecutionError {
    Retryable(String),
    Permanent(String),
}

impl JobExecutionError {
    pub fn message(&self) -> &str {
        match self {
            Self::Retryable(m) | Self::Permanent(m) => m,
        }
    }

    pub fn is_retryable(&self) -> bool {
        matches!(self, Self::Retryable(_))
    }
}

pub trait JobHandler: Send + Sync {
    fn kind(&self) -> &'static str;
    fn handle<'a>(&'a self, job: &'a ClaimedJob) -> JobFuture<'a>;
}

pub fn retry_backoff_secs(attempts: i16) -> i64 {
    match attempts {
        ..=1 => 5,
        2 => 30,
        3 => 120,
        _ => 300,
    }
}
