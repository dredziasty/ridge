ALTER TABLE routes ADD COLUMN IF NOT EXISTS studio_config JSONB;

UPDATE routes r
SET studio_config = rsc.studio_config
FROM route_studio_configs rsc
WHERE rsc.route_id = r.id AND rsc.user_id = r.user_id;

DROP TABLE IF EXISTS route_studio_configs;
