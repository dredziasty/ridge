use super::{
    error::JobError,
    model::EnqueueJobRequest,
    repo::{self, EnqueueParams},
};
use serde::Serialize;
use sqlx::PgPool;
use std::sync::Arc;
use tokio::sync::Notify;
use uuid::Uuid;

#[derive(Clone)]
pub struct JobQueue {
    db: PgPool,
    notify: Arc<Notify>,
}

impl JobQueue {
    pub fn new(db: PgPool) -> Self {
        Self {
            db,
            notify: Arc::new(Notify::new()),
        }
    }

    pub(crate) fn notify_handle(&self) -> Arc<Notify> {
        Arc::clone(&self.notify)
    }

    pub(crate) fn db(&self) -> &PgPool {
        &self.db
    }

    pub async fn enqueue_json<T: Serialize>(
        &self,
        kind: &str,
        payload: &T,
        created_by: Option<Uuid>,
        dedupe_key: Option<String>,
    ) -> Result<Option<Uuid>, JobError> {
        let value = serde_json::to_value(payload)?;
        self.enqueue(EnqueueJobRequest {
            kind: kind.to_string(),
            payload: value,
            priority: 0,
            max_attempts: 3,
            created_by,
            dedupe_key,
        })
        .await
    }

    pub async fn enqueue(&self, req: EnqueueJobRequest) -> Result<Option<Uuid>, JobError> {
        let id = repo::enqueue(
            &self.db,
            EnqueueParams {
                kind: &req.kind,
                priority: req.priority,
                payload: req.payload,
                max_attempts: req.max_attempts.clamp(1, 10),
                created_by: req.created_by,
                dedupe_key: req.dedupe_key.as_deref(),
            },
        )
        .await?;
        if id.is_some() {
            self.notify.notify_one();
        }
        Ok(id)
    }

    pub async fn cancel_by_dedupe_key(&self, kind: &str, dedupe_key: &str) -> Result<u64, JobError> {
        Ok(repo::cancel_by_dedupe_key(&self.db, kind, dedupe_key).await?)
    }
}
