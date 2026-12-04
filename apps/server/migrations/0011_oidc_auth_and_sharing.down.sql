DROP INDEX IF EXISTS idx_studio_presets_user_id;
DROP INDEX IF EXISTS idx_studio_presets_default_per_user;
DROP INDEX IF EXISTS idx_studio_presets_default_system;

ALTER TABLE studio_presets
    DROP COLUMN IF EXISTS user_id;

UPDATE studio_presets
SET is_default = FALSE
WHERE is_default = TRUE
  AND id NOT IN (
      SELECT id FROM studio_presets WHERE is_default = TRUE ORDER BY created_at ASC LIMIT 1
  );

CREATE UNIQUE INDEX IF NOT EXISTS idx_studio_presets_single_default
    ON studio_presets (is_default)
    WHERE is_default = TRUE;

DROP INDEX IF EXISTS idx_routes_user_id_created;

ALTER TABLE routes
    DROP COLUMN IF EXISTS user_id;

DROP TABLE IF EXISTS route_shares;
DROP TABLE IF EXISTS oidc_auth_requests;
DROP TABLE IF EXISTS sessions;
DROP TABLE IF EXISTS users;
