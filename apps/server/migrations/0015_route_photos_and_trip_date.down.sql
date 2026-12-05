DROP INDEX IF EXISTS idx_route_photos_location_gist;
DROP INDEX IF EXISTS idx_route_photos_route_order;
DROP TABLE IF EXISTS route_photos;

ALTER TABLE routes
    DROP COLUMN IF EXISTS trip_date;
