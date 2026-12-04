CREATE TABLE IF NOT EXISTS water_features (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    kind TEXT NOT NULL,
    geom GEOMETRY(Geometry, 4326) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_water_features_geom
    ON water_features
    USING GIST (geom);