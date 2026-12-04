ALTER TABLE routes
    ADD COLUMN IF NOT EXISTS tags TEXT[] NOT NULL DEFAULT '{}',
    ADD COLUMN IF NOT EXISTS planned_for_print BOOLEAN NOT NULL DEFAULT FALSE;

CREATE INDEX IF NOT EXISTS idx_routes_tags_gin
    ON routes USING GIN (tags);

CREATE TABLE IF NOT EXISTS route_prints (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    route_id UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    label TEXT NOT NULL,
    mode TEXT NOT NULL DEFAULT 'inlay',
    preset_name TEXT,
    dimensions_mm TEXT,
    notes TEXT NOT NULL DEFAULT '',
    studio_config JSONB,
    printed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_route_prints_route_id
    ON route_prints (route_id, printed_at DESC);
