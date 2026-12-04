UPDATE routes SET ascent_m = 0.0 WHERE ascent_m IS NULL;

ALTER TABLE routes
    DROP COLUMN elevation_profile,
    ALTER COLUMN ascent_m SET DEFAULT 0,
    ALTER COLUMN ascent_m SET NOT NULL;