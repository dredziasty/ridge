use super::{
    dto::{PhotoFailedEventDto, PhotoReadyEventDto, RoutePhotoDto},
    error::PhotoError,
    exif::extract_exif,
    processor::PhotoProcessor,
    repo::{self, MarkReadyParams},
    service::cleanup_keys,
};
use crate::{
    jobs::{ClaimedJob, JobExecutionError, JobFuture, JobHandler},
    realtime::{EVENT_PHOTO_STORAGE_CHANGED, EventAudience, RealtimeHub},
    routes,
    storage::{PhotoStorage, StorageError, photo_full_key, photo_thumb_key},
};
use serde::{Deserialize, Serialize};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

pub const PHOTO_PROCESS_JOB_KIND: &str = "photo_process";

#[derive(Debug, Serialize, Deserialize)]
pub struct PhotoProcessPayload {
    pub route_id: Uuid,
    pub photo_id: Uuid,
}

pub struct PhotoProcessJobHandler {
    db: PgPool,
    storage: Arc<dyn PhotoStorage>,
    processor: Arc<PhotoProcessor>,
    realtime: Arc<RealtimeHub>,
}

impl PhotoProcessJobHandler {
    pub fn new(
        db: PgPool,
        storage: Arc<dyn PhotoStorage>,
        processor: Arc<PhotoProcessor>,
        realtime: Arc<RealtimeHub>,
    ) -> Self {
        Self {
            db,
            storage,
            processor,
            realtime,
        }
    }

    #[tracing::instrument(name = "photo.process", skip_all, fields(job.id = %job.id, route.id = tracing::field::Empty, photo.id = tracing::field::Empty))]
    async fn run_job(&self, job: &ClaimedJob) -> Result<Option<serde_json::Value>, JobExecutionError> {
        let payload: PhotoProcessPayload = serde_json::from_value(job.payload.clone())
            .map_err(|err| JobExecutionError::Permanent(format!("Invalid photo job payload: {err}")))?;
        let span = tracing::Span::current();
        span.record("route.id", tracing::field::display(payload.route_id));
        span.record("photo.id", tracing::field::display(payload.photo_id));

        let Some(row) = repo::mark_processing(&self.db, payload.route_id, payload.photo_id)
            .await
            .map_err(|err| JobExecutionError::Retryable(format!("DB error: {err}")))?
        else {
            // Photo was deleted before worker picked it up.
            return Ok(None);
        };
        self.realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);

        let Some(original_key) = row.original_key else {
            self.fail_photo(payload.route_id, payload.photo_id, "Original image missing")
                .await;
            return Err(JobExecutionError::Permanent("Original image key missing".into()));
        };

        let raw_bytes = match self.storage.get(&original_key).await {
            Ok(bytes) => bytes,
            Err(StorageError::NotFound) => {
                self.fail_photo(payload.route_id, payload.photo_id, "Original file missing on disk")
                    .await;
                return Err(JobExecutionError::Permanent("Original file not found".into()));
            }
            Err(err) => {
                return self
                    .handle_failure(job, payload, JobExecutionError::Retryable(err.to_string()))
                    .await;
            }
        };

        let exif = extract_exif(&raw_bytes, None);
        let processed = match self.processor.process(raw_bytes, exif.orientation).await {
            Ok(p) => p,
            Err(err) => {
                let exec_err = match err {
                    PhotoError::UnsupportedFormat(m)
                    | PhotoError::InvalidInput(m)
                    | PhotoError::Processing(m) => JobExecutionError::Permanent(m),
                    other => JobExecutionError::Retryable(other.to_string()),
                };
                return self.handle_failure(job, payload, exec_err).await;
            }
        };

        let full_key = photo_full_key(payload.route_id, payload.photo_id);
        let thumb_key = photo_thumb_key(payload.route_id, payload.photo_id);
        let full_size = processed.full_webp.len() as i64;
        let thumb_size = processed.thumb_webp.len() as i64;

        if let Err(err) = self.storage.put(&full_key, processed.full_webp).await {
            return self
                .handle_failure(job, payload, JobExecutionError::Retryable(err.to_string()))
                .await;
        }
        if let Err(err) = self.storage.put(&thumb_key, processed.thumb_webp).await {
            cleanup_keys(self.storage.as_ref(), &[full_key]).await;
            return self
                .handle_failure(job, payload, JobExecutionError::Retryable(err.to_string()))
                .await;
        }

        let keep_original = self.processor.config().store_original;
        let updated = match repo::mark_ready(
            &self.db,
            MarkReadyParams {
                id: payload.photo_id,
                route_id: payload.route_id,
                storage_key: &full_key,
                thumb_key: &thumb_key,
                width: processed.width as i32,
                height: processed.height as i32,
                size_bytes: full_size,
                thumb_size_bytes: thumb_size,
                keep_original,
            },
        )
        .await
        {
            Ok(opt) => opt,
            Err(err) => {
                cleanup_keys(self.storage.as_ref(), &[full_key, thumb_key]).await;
                return self
                    .handle_failure(job, payload, JobExecutionError::Retryable(err.to_string()))
                    .await;
            }
        };

        let Some(photo_row) = updated else {
            // Photo was deleted while processing; clean up newly written WebP blobs.
            cleanup_keys(self.storage.as_ref(), &[full_key, thumb_key]).await;
            self.realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
            return Ok(None);
        };

        if !keep_original {
            cleanup_keys(self.storage.as_ref(), &[original_key]).await;
        }

        let dto = RoutePhotoDto::from(photo_row);
        self.publish_ready(payload.route_id, dto).await;
        self.realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
        Ok(None)
    }

    async fn handle_failure(
        &self,
        job: &ClaimedJob,
        payload: PhotoProcessPayload,
        err: JobExecutionError,
    ) -> Result<Option<serde_json::Value>, JobExecutionError> {
        if !err.is_retryable() || !job.has_retries_left() {
            self.fail_photo(payload.route_id, payload.photo_id, err.message())
                .await;
        }
        Err(err)
    }

    async fn fail_photo(&self, route_id: Uuid, photo_id: Uuid, reason: &str) {
        let msg: String = reason.chars().take(300).collect();
        let _ = repo::mark_failed(&self.db, route_id, photo_id, &msg).await;
        self.realtime.notify_admins(EVENT_PHOTO_STORAGE_CHANGED);
        if let Ok(members) = routes::list_route_member_ids(&self.db, route_id).await
            && !members.is_empty()
        {
            self.realtime.publish(
                EventAudience::Users(members),
                &PhotoFailedEventDto::new(route_id.to_string(), photo_id.to_string(), msg),
            );
        }
    }

    async fn publish_ready(&self, route_id: Uuid, dto: RoutePhotoDto) {
        if let Ok(members) = routes::list_route_member_ids(&self.db, route_id).await
            && !members.is_empty()
        {
            self.realtime.publish(
                EventAudience::Users(members),
                &PhotoReadyEventDto::new(route_id.to_string(), dto),
            );
        }
    }
}

impl JobHandler for PhotoProcessJobHandler {
    fn kind(&self) -> &'static str {
        PHOTO_PROCESS_JOB_KIND
    }

    fn handle<'a>(&'a self, job: &'a ClaimedJob) -> JobFuture<'a> {
        Box::pin(self.run_job(job))
    }
}
