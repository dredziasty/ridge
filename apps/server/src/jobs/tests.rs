use super::model::{ClaimedJob, JobExecutionError, retry_backoff_secs};
use serde_json::json;
use uuid::Uuid;

#[test]
fn retry_backoff_scales_progressively() {
    assert_eq!(retry_backoff_secs(1), 5);
    assert_eq!(retry_backoff_secs(2), 30);
    assert_eq!(retry_backoff_secs(3), 120);
    assert_eq!(retry_backoff_secs(4), 300);
    assert_eq!(retry_backoff_secs(9), 300);
}

#[test]
fn claimed_job_tracks_remaining_retries() {
    let mut job = ClaimedJob {
        id: Uuid::now_v7(),
        kind: "photo_process".into(),
        payload: json!({}),
        attempts: 1,
        max_attempts: 3,
    };
    assert!(job.has_retries_left());
    job.attempts = 3;
    assert!(!job.has_retries_left());
}

#[test]
fn job_execution_error_distinguishes_retryable_and_permanent() {
    let retryable = JobExecutionError::Retryable("disk busy".into());
    assert!(retryable.is_retryable());
    assert_eq!(retryable.message(), "disk busy");

    let permanent = JobExecutionError::Permanent("corrupt jpeg".into());
    assert!(!permanent.is_retryable());
    assert_eq!(permanent.message(), "corrupt jpeg");
}
