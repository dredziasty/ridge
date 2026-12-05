CREATE TABLE IF NOT EXISTS background_jobs (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    kind TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'running', 'succeeded', 'failed', 'cancelled')),
    priority SMALLINT NOT NULL DEFAULT 0,
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    result JSONB,
    error TEXT,
    attempts SMALLINT NOT NULL DEFAULT 0,
    max_attempts SMALLINT NOT NULL DEFAULT 3,
    run_after TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    locked_at TIMESTAMPTZ,
    locked_by TEXT,
    started_at TIMESTAMPTZ,
    finished_at TIMESTAMPTZ,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    dedupe_key TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_background_jobs_runnable
    ON background_jobs (priority DESC, run_after ASC, created_at ASC)
    WHERE status = 'pending';

CREATE UNIQUE INDEX IF NOT EXISTS idx_background_jobs_active_dedupe
    ON background_jobs (kind, dedupe_key)
    WHERE dedupe_key IS NOT NULL AND status IN ('pending', 'running');

CREATE INDEX IF NOT EXISTS idx_background_jobs_kind_status
    ON background_jobs (kind, status, updated_at DESC);

ALTER TABLE route_photos
    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'ready'
        CHECK (status IN ('pending', 'processing', 'ready', 'failed')),
    ADD COLUMN IF NOT EXISTS processing_error TEXT,
    ADD COLUMN IF NOT EXISTS job_id UUID REFERENCES background_jobs(id) ON DELETE SET NULL,
    DROP COLUMN IF EXISTS caption;

CREATE INDEX IF NOT EXISTS idx_route_photos_pending_status
    ON route_photos (created_at ASC)
    WHERE status IN ('pending', 'processing');
