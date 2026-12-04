DROP TABLE IF EXISTS place_aliases;

ALTER TABLE places
    DROP CONSTRAINT IF EXISTS places_osm_type_osm_id_key;

DELETE FROM places WHERE osm_type <> 'node';

ALTER TABLE places
    ADD CONSTRAINT places_osm_id_key UNIQUE (osm_id);

ALTER TABLE places
    DROP COLUMN IF EXISTS is_polish,
    DROP COLUMN IF EXISTS has_wiki,
    DROP COLUMN IF EXISTS prominence_m,
    DROP COLUMN IF EXISTS alt_name,
    DROP COLUMN IF EXISTS osm_type;
