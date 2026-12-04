ALTER TABLE basemap_providers
    ALTER COLUMN max_zoom SET DEFAULT 14;

UPDATE basemap_providers SET max_zoom = 14 WHERE id = 'freemap' AND max_zoom = 16;
UPDATE basemap_providers SET max_zoom = 14 WHERE id = 'opentopo' AND max_zoom = 17;
UPDATE basemap_providers SET max_zoom = 14 WHERE id = 'esri' AND max_zoom = 18;
UPDATE basemap_providers SET max_zoom = 14 WHERE id = 'osm' AND max_zoom = 19;
