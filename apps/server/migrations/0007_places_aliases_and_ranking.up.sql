ALTER TABLE places
    ADD COLUMN IF NOT EXISTS osm_type TEXT NOT NULL DEFAULT 'node',
    ADD COLUMN IF NOT EXISTS alt_name TEXT,
    ADD COLUMN IF NOT EXISTS prominence_m INTEGER,
    ADD COLUMN IF NOT EXISTS has_wiki BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS is_polish BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE places
    DROP CONSTRAINT IF EXISTS places_osm_id_key;

ALTER TABLE places
    ADD CONSTRAINT places_osm_type_osm_id_key UNIQUE (osm_type, osm_id);

CREATE TABLE IF NOT EXISTS place_aliases (
    place_id UUID NOT NULL REFERENCES places(id) ON DELETE CASCADE,
    alias_norm TEXT NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    is_polish BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (place_id, alias_norm)
);

CREATE INDEX IF NOT EXISTS idx_place_aliases_exact
    ON place_aliases (alias_norm);

CREATE INDEX IF NOT EXISTS idx_place_aliases_prefix
    ON place_aliases (alias_norm text_pattern_ops);

CREATE INDEX IF NOT EXISTS idx_place_aliases_trgm
    ON place_aliases USING GIN (alias_norm gin_trgm_ops);
