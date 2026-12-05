use serde_json::Value;
use sqlx::{FromRow, PgPool, types::Json as SqlxJson};
use uuid::Uuid;

#[derive(FromRow)]
pub struct ClaimedJobRow {
    pub id: Uuid,
    pub kind: String,
    pub payload: SqlxJson<Value>,
    pub attempts: i16,
    pub max_attempts: i16,
}

pub struct EnqueueParams<'a> {
    pub kind: &'a str,
    pub priority: i16,
    pub payload: Value,
    pub max_attempts: i16,
    pub created_by: Option<Uuid>,
    pub dedupe_key: Option<&'a str>,
}

pub async fn enqueue(db: &PgPool, params: EnqueueParams<'_>) -> Result<Option<Uuid>, sqlx::Error> {
    sqlx::query_scalar(
        "INSERT INTO background_jobs (kind, priority, payload, max_attempts, created_by, dedupe_key)
         VALUES ($1, $2, $3, $4, $5, $6)
         ON CONFLICT (kind, dedupe_key)
             WHERE dedupe_key IS NOT NULL AND status IN ('pending', 'running')
             DO NOTHING
         RETURNING id",
    )
    .bind(params.kind)
    .bind(params.priority)
    .bind(SqlxJson(params.payload))
    .bind(params.max_attempts)
    .bind(params.created_by)
    .bind(params.dedupe_key)
    .fetch_optional(db)
    .await
}

pub async fn claim_next(
    db: &PgPool,
    worker_id: &str,
    kinds: &[String],
) -> Result<Option<ClaimedJobRow>, sqlx::Error> {
    if kinds.is_empty() {
        return Ok(None);
    }
    sqlx::query_as::<_, ClaimedJobRow>(
        "UPDATE background_jobs
         SET status = 'running',
             attempts = attempts + 1,
             locked_at = NOW(),
             locked_by = $1,
             started_at = COALESCE(started_at, NOW()),
             updated_at = NOW()
         WHERE id = (
             SELECT id
             FROM background_jobs
             WHERE status = 'pending'
               AND kind = ANY($2)
               AND run_after <= NOW()
             ORDER BY priority DESC, run_after ASC, created_at ASC
             FOR UPDATE SKIP LOCKED
             LIMIT 1
         )
         RETURNING id, kind, payload, attempts, max_attempts, created_by",
    )
    .bind(worker_id)
    .bind(kinds)
    .fetch_optional(db)
    .await
}

pub async fn mark_succeeded(
    db: &PgPool,
    job_id: Uuid,
    result: Option<&Value>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE background_jobs
         SET status = 'succeeded',
             result = $2,
             error = NULL,
             locked_at = NULL,
             locked_by = NULL,
             finished_at = NOW(),
             updated_at = NOW()
         WHERE id = $1",
    )
    .bind(job_id)
    .bind(result.map(SqlxJson))
    .execute(db)
    .await?;
    Ok(())
}

pub async fn mark_retry(
    db: &PgPool,
    job_id: Uuid,
    error: &str,
    backoff_secs: i64,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE background_jobs
         SET status = 'pending',
             error = $2,
             run_after = NOW() + make_interval(secs => $3::double precision),
             locked_at = NULL,
             locked_by = NULL,
             updated_at = NOW()
         WHERE id = $1",
    )
    .bind(job_id)
    .bind(error)
    .bind(backoff_secs)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn mark_failed(db: &PgPool, job_id: Uuid, error: &str) -> Result<(), sqlx::Error> {
    sqlx::query(
        "UPDATE background_jobs
         SET status = 'failed',
             error = $2,
             locked_at = NULL,
             locked_by = NULL,
             finished_at = NOW(),
             updated_at = NOW()
         WHERE id = $1",
    )
    .bind(job_id)
    .bind(error)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn cancel_by_dedupe_key(
    db: &PgPool,
    kind: &str,
    dedupe_key: &str,
) -> Result<u64, sqlx::Error> {
    let res = sqlx::query(
        "UPDATE background_jobs
         SET status = 'cancelled',
             finished_at = NOW(),
             updated_at = NOW()
         WHERE kind = $1
           AND dedupe_key = $2
           AND status = 'pending'",
    )
    .bind(kind)
    .bind(dedupe_key)
    .execute(db)
    .await?;
    Ok(res.rows_affected())
}

pub async fn recover_stale_running(
    db: &PgPool,
    stale_after_secs: i64,
) -> Result<u64, sqlx::Error> {
    let res = sqlx::query(
        "UPDATE background_jobs
         SET status = CASE WHEN attempts >= max_attempts THEN 'failed' ELSE 'pending' END,
             error = CASE
                 WHEN attempts >= max_attempts THEN COALESCE(error, 'Worker interrupted after max attempts')
                 ELSE error
             END,
             locked_at = NULL,
             locked_by = NULL,
             finished_at = CASE WHEN attempts >= max_attempts THEN NOW() ELSE finished_at END,
             updated_at = NOW()
         WHERE status = 'running'
           AND (locked_at IS NULL OR locked_at < NOW() - make_interval(secs => $1::double precision))",
    )
    .bind(stale_after_secs)
    .execute(db)
    .await?;
    Ok(res.rows_affected())
}

pub async fn purge_finished_older_than(db: &PgPool, retention_days: i64) -> Result<u64, sqlx::Error> {
    let res = sqlx::query(
        "DELETE FROM background_jobs
         WHERE status IN ('succeeded', 'failed', 'cancelled')
           AND finished_at < NOW() - make_interval(days => $1::int)",
    )
    .bind(retention_days as i32)
    .execute(db)
    .await?;
    Ok(res.rows_affected())
}
