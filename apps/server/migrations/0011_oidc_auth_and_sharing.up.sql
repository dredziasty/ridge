CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    oidc_issuer TEXT NOT NULL,
    oidc_subject TEXT NOT NULL,
    username TEXT NOT NULL,
    display_name TEXT NOT NULL DEFAULT '',
    role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('admin', 'user')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_login_at TIMESTAMPTZ,
    UNIQUE (oidc_issuer, oidc_subject)
);

CREATE INDEX IF NOT EXISTS idx_users_active_username
    ON users (is_active, username);

CREATE TABLE IF NOT EXISTS sessions (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash BYTEA NOT NULL UNIQUE,
    user_agent TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_sessions_user_id
    ON sessions (user_id);

CREATE INDEX IF NOT EXISTS idx_sessions_expires_at
    ON sessions (expires_at);

CREATE TABLE IF NOT EXISTS oidc_auth_requests (
    state_hash BYTEA PRIMARY KEY,
    tx_hash BYTEA NOT NULL,
    nonce TEXT NOT NULL,
    pkce_verifier TEXT NOT NULL,
    return_to TEXT NOT NULL DEFAULT '/',
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_oidc_auth_requests_expires_at
    ON oidc_auth_requests (expires_at);

CREATE TABLE IF NOT EXISTS route_shares (
    route_id UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    permission TEXT NOT NULL DEFAULT 'editor' CHECK (permission IN ('viewer', 'editor')),
    shared_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (route_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_route_shares_user_id
    ON route_shares (user_id, created_at DESC);

ALTER TABLE routes
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES users(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS idx_routes_user_id_created
    ON routes (user_id, created_at DESC);

ALTER TABLE studio_presets
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES users(id) ON DELETE CASCADE;

DROP INDEX IF EXISTS idx_studio_presets_single_default;

CREATE UNIQUE INDEX IF NOT EXISTS idx_studio_presets_default_system
    ON studio_presets (is_default)
    WHERE user_id IS NULL AND is_default = TRUE;

CREATE UNIQUE INDEX IF NOT EXISTS idx_studio_presets_default_per_user
    ON studio_presets (user_id)
    WHERE user_id IS NOT NULL AND is_default = TRUE;

CREATE INDEX IF NOT EXISTS idx_studio_presets_user_id
    ON studio_presets (user_id);
