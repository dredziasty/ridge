CREATE TABLE IF NOT EXISTS user_recent_place_searches (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    place_id TEXT NOT NULL,
    name TEXT NOT NULL,
    alt_name TEXT,
    kind TEXT NOT NULL,
    elevation_m INTEGER,
    lon DOUBLE PRECISION NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    searched_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, place_id)
);

CREATE INDEX IF NOT EXISTS idx_user_recent_place_searches_user_recent
    ON user_recent_place_searches (user_id, searched_at DESC);
