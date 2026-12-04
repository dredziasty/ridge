DROP TABLE IF EXISTS route_prints;
DROP INDEX IF EXISTS idx_routes_tags_gin;

ALTER TABLE routes
    DROP COLUMN IF EXISTS planned_for_print,
    DROP COLUMN IF EXISTS tags;
