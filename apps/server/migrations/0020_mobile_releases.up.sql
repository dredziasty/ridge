-- Self-hosted mobile release metadata and per-ABI binary artifacts.

CREATE TABLE mobile_releases (
    id           UUID PRIMARY KEY,
    platform     TEXT NOT NULL CHECK (platform IN ('android', 'ios')),
    version_name TEXT NOT NULL,
    version_code INTEGER NOT NULL CHECK (version_code > 0),
    changelog    TEXT NOT NULL DEFAULT '',
    published_by UUID REFERENCES users(id) ON DELETE SET NULL,
    published_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (platform, version_code)
);

CREATE TABLE mobile_release_artifacts (
    id          UUID PRIMARY KEY,
    release_id  UUID NOT NULL REFERENCES mobile_releases(id) ON DELETE CASCADE,
    abi         TEXT NOT NULL CHECK (abi IN ('arm64-v8a', 'armeabi-v7a', 'x86_64', 'universal')),
    file_name   TEXT NOT NULL,
    storage_key TEXT NOT NULL UNIQUE,
    size_bytes  BIGINT NOT NULL CHECK (size_bytes > 0),
    sha256      TEXT NOT NULL CHECK (length(sha256) = 64),
    mime_type   TEXT NOT NULL DEFAULT 'application/vnd.android.package-archive',
    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (release_id, abi)
);

CREATE INDEX idx_mobile_releases_platform_code
    ON mobile_releases (platform, version_code DESC);
