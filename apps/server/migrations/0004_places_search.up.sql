CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE IF NOT EXISTS places (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    osm_id BIGINT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    name_norm TEXT NOT NULL,
    kind TEXT NOT NULL,
    elevation_m INTEGER,
    lon DOUBLE PRECISION NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    importance SMALLINT NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_places_name_trgm
    ON places USING GIN (name_norm gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_places_name_prefix
    ON places (name_norm text_pattern_ops);
