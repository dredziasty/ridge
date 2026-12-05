ALTER TABLE routes
    ADD COLUMN IF NOT EXISTS trip_date DATE;

CREATE TABLE IF NOT EXISTS route_photos (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    route_id UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    uploaded_by UUID REFERENCES users(id) ON DELETE SET NULL,
    storage_key TEXT NOT NULL,
    thumb_key TEXT NOT NULL,
    original_key TEXT,
    original_mime TEXT NOT NULL DEFAULT 'image/jpeg',
    original_size_bytes BIGINT NOT NULL DEFAULT 0,
    original_filename TEXT NOT NULL DEFAULT '',
    caption TEXT NOT NULL DEFAULT '',
    width INTEGER NOT NULL,
    height INTEGER NOT NULL,
    size_bytes BIGINT NOT NULL,
    thumb_size_bytes BIGINT NOT NULL,
    taken_at TIMESTAMPTZ,
    location GEOMETRY(Point, 4326),
    location_source TEXT NOT NULL DEFAULT 'none'
        CHECK (location_source IN ('exif', 'gpx_time', 'manual', 'none')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_route_photos_route_order
    ON route_photos (route_id, COALESCE(taken_at, created_at) ASC, created_at ASC);

CREATE INDEX IF NOT EXISTS idx_route_photos_location_gist
    ON route_photos USING GIST (location);
