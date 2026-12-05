DROP INDEX IF EXISTS idx_route_photos_pending_status;

ALTER TABLE route_photos
    ADD COLUMN IF NOT EXISTS caption TEXT NOT NULL DEFAULT '',
    DROP COLUMN IF EXISTS job_id,
    DROP COLUMN IF EXISTS processing_error,
    DROP COLUMN IF EXISTS status;

DROP INDEX IF EXISTS idx_background_jobs_kind_status;
DROP INDEX IF EXISTS idx_background_jobs_active_dedupe;
DROP INDEX IF EXISTS idx_background_jobs_runnable;
DROP TABLE IF EXISTS background_jobs;
