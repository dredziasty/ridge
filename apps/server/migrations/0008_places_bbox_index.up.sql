CREATE INDEX IF NOT EXISTS idx_places_lon_lat
    ON places (lon, lat);
