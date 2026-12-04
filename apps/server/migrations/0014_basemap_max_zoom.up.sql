ALTER TABLE basemap_providers
    ALTER COLUMN max_zoom SET DEFAULT 18;

UPDATE basemap_providers SET max_zoom = 16 WHERE id = 'freemap' AND max_zoom = 14;
UPDATE basemap_providers SET max_zoom = 17 WHERE id = 'opentopo' AND max_zoom = 14;
UPDATE basemap_providers SET max_zoom = 18 WHERE id = 'esri' AND max_zoom = 14;
UPDATE basemap_providers SET max_zoom = 19 WHERE id = 'osm' AND max_zoom = 14;
