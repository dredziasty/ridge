CREATE TABLE IF NOT EXISTS route_studio_configs (
    route_id UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    studio_config JSONB NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (route_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_route_studio_configs_user_id
    ON route_studio_configs (user_id);

INSERT INTO route_studio_configs (route_id, user_id, studio_config, updated_at)
SELECT id, user_id, studio_config, updated_at
FROM routes
WHERE user_id IS NOT NULL AND studio_config IS NOT NULL
ON CONFLICT (route_id, user_id) DO NOTHING;

ALTER TABLE routes DROP COLUMN IF EXISTS studio_config;
