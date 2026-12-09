ALTER TABLE oidc_auth_requests
    ADD COLUMN IF NOT EXISTS mobile_code_challenge TEXT,
    ADD COLUMN IF NOT EXISTS mobile_redirect_uri TEXT;

CREATE TABLE IF NOT EXISTS mobile_auth_codes (
    code_hash BYTEA PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    code_challenge TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_mobile_auth_codes_expires_at
    ON mobile_auth_codes (expires_at);
