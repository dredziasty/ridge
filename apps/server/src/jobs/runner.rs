use super::{
    model::{ClaimedJob, JobConfig, JobHandler, retry_backoff_secs},
    queue::JobQueue,
    repo,
};
use crate::telemetry::metrics::record_job_execution;
use sqlx::PgPool;
use std::collections::HashMap;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::{Notify, watch};
use tokio::task::JoinHandle;
use tracing::{Instrument, debug, info, warn};

const IDLE_POLL_INTERVAL: Duration = Duration::from_secs(5);
const SWEEP_INTERVAL: Duration = Duration::from_secs(60);

pub struct JobRunner {
    queue: Arc<JobQueue>,
    config: JobConfig,
    handlers: HashMap<&'static str, Arc<dyn JobHandler>>,
}

impl JobRunner {
    pub fn new(queue: Arc<JobQueue>, config: JobConfig) -> Self {
        Self {
            queue,
            config,
            handlers: HashMap::new(),
        }
    }

    pub fn register(mut self, handler: Arc<dyn JobHandler>) -> Self {
        self.handlers.insert(handler.kind(), handler);
        self
    }

    pub async fn start(self, shutdown: watch::Receiver<bool>) -> Vec<JoinHandle<()>> {
        let db = self.queue.db().clone();
        // Recover any jobs left in `running` state from an interrupted server instance.
        match repo::recover_stale_running(&db, 0).await {
            Ok(count) if count > 0 => {
                info!(recovered = count, "Recovered interrupted background jobs on startup");
            }
            Err(err) => {
                warn!(error = %err, "Failed to recover stale background jobs on startup");
            }
            _ => {}
        }

        let handlers = Arc::new(self.handlers);
        let kinds: Arc<Vec<String>> = Arc::new(handlers.keys().map(|k| (*k).to_string()).collect());
        let notify = self.queue.notify_handle();
        let mut tasks = Vec::with_capacity(self.config.workers + 1);

        info!(
            workers = self.config.workers,
            kinds = ?kinds.as_slice(),
            "Starting background job runner"
        );

        for idx in 0..self.config.workers {
            let worker_id = format!("worker-{idx}");
            let db_clone = db.clone();
            let handlers_clone = Arc::clone(&handlers);
            let kinds_clone = Arc::clone(&kinds);
            let notify_clone = Arc::clone(&notify);
            let shutdown_rx = shutdown.clone();

            tasks.push(tokio::spawn(async move {
                worker_loop(
                    worker_id,
                    db_clone,
                    handlers_clone,
                    kinds_clone,
                    notify_clone,
                    shutdown_rx,
                )
                .await;
            }));
        }

        let sweep_db = db.clone();
        let sweep_notify = Arc::clone(&notify);
        let stale_secs = self.config.stale_lock_secs;
        let retention_days = self.config.retention_days;
        let sweep_shutdown = shutdown;
        tasks.push(tokio::spawn(async move {
            maintenance_loop(
                sweep_db,
                sweep_notify,
                stale_secs,
                retention_days,
                sweep_shutdown,
            )
            .await;
        }));

        notify.notify_waiters();
        tasks
    }
}

async fn worker_loop(
    worker_id: String,
    db: PgPool,
    handlers: Arc<HashMap<&'static str, Arc<dyn JobHandler>>>,
    kinds: Arc<Vec<String>>,
    notify: Arc<Notify>,
    mut shutdown: watch::Receiver<bool>,
) {
    loop {
        if *shutdown.borrow() {
            break;
        }

        match repo::claim_next(&db, &worker_id, &kinds).await {
            Ok(Some(row)) => {
                let job = ClaimedJob {
                    id: row.id,
                    kind: row.kind,
                    payload: row.payload.0,
                    attempts: row.attempts,
                    max_attempts: row.max_attempts,
                };
                execute_claimed_job(&db, &worker_id, &handlers, &job).await;
                continue;
            }
            Ok(None) => {}
            Err(err) => {
                warn!(error = %err, worker = %worker_id, "Failed to claim background job");
            }
        }

        tokio::select! {
            () = notify.notified() => {}
            () = tokio::time::sleep(IDLE_POLL_INTERVAL) => {}
            _ = shutdown.changed() => {
                if *shutdown.borrow() {
                    break;
                }
            }
        }
    }
    debug!(worker = %worker_id, "Background job worker stopped");
}

async fn execute_claimed_job(
    db: &PgPool,
    worker_id: &str,
    handlers: &HashMap<&'static str, Arc<dyn JobHandler>>,
    job: &ClaimedJob,
) {
    let span = tracing::info_span!(
        "job.execute",
        "otel.name" = %format!("job {}", job.kind),
        "otel.kind" = "consumer",
        job.id = %job.id,
        job.kind = %job.kind,
        job.attempt = job.attempts,
        worker.id = %worker_id,
    );

    async move {
        let Some(handler) = handlers.get(job.kind.as_str()) else {
            record_job_execution(&job.kind, 0.0, "failed");
            let _ = repo::mark_failed(db, job.id, "No registered handler for job kind").await;
            return;
        };

        let started = Instant::now();
        debug!(job_id = %job.id, kind = %job.kind, attempt = job.attempts, worker = %worker_id, "Running background job");
        match handler.handle(job).await {
            Ok(result) => {
                record_job_execution(&job.kind, started.elapsed().as_secs_f64(), "succeeded");
                if let Err(err) = repo::mark_succeeded(db, job.id, result.as_ref()).await {
                    warn!(error = %err, job_id = %job.id, "Failed to mark background job succeeded");
                }
            }
            Err(exec_err) => {
                let elapsed = started.elapsed().as_secs_f64();
                let msg: String = exec_err.message().chars().take(500).collect();
                if exec_err.is_retryable() && job.has_retries_left() {
                    record_job_execution(&job.kind, elapsed, "retry");
                    let backoff = retry_backoff_secs(job.attempts);
                    warn!(
                        job_id = %job.id,
                        kind = %job.kind,
                        attempt = job.attempts,
                        backoff_secs = backoff,
                        error = %msg,
                        "Background job failed transiently; scheduling retry"
                    );
                    let _ = repo::mark_retry(db, job.id, &msg, backoff).await;
                } else {
                    record_job_execution(&job.kind, elapsed, "failed");
                    warn!(
                        job_id = %job.id,
                        kind = %job.kind,
                        attempt = job.attempts,
                        error = %msg,
                        "Background job failed permanently"
                    );
                    let _ = repo::mark_failed(db, job.id, &msg).await;
                }
            }
        }
    }
    .instrument(span)
    .await;
}

async fn maintenance_loop(
    db: PgPool,
    notify: Arc<Notify>,
    stale_secs: i64,
    retention_days: i64,
    mut shutdown: watch::Receiver<bool>,
) {
    loop {
        tokio::select! {
            () = tokio::time::sleep(SWEEP_INTERVAL) => {}
            _ = shutdown.changed() => {
                if *shutdown.borrow() {
                    break;
                }
            }
        }

        if let Ok(recovered) = repo::recover_stale_running(&db, stale_secs).await
            && recovered > 0
        {
            info!(recovered, "Recovered stale running background jobs");
            notify.notify_waiters();
        }
        if let Err(err) = repo::purge_finished_older_than(&db, retention_days).await {
            warn!(error = %err, "Failed to purge old background jobs");
        }
    }
}
