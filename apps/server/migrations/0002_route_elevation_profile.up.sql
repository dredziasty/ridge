ALTER TABLE routes
    ALTER COLUMN ascent_m DROP NOT NULL,
    ALTER COLUMN ascent_m DROP DEFAULT,
    ADD COLUMN elevation_profile JSONB;

UPDATE routes SET ascent_m = NULL WHERE ascent_m = 0.0;