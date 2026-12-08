CREATE TABLE IF NOT EXISTS route_stats_exclusions (
    route_id UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (route_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_route_stats_exclusions_user_id
    ON route_stats_exclusions (user_id);
