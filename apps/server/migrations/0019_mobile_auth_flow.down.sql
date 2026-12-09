DROP TABLE IF EXISTS mobile_auth_codes;

ALTER TABLE oidc_auth_requests
    DROP COLUMN IF EXISTS mobile_redirect_uri,
    DROP COLUMN IF EXISTS mobile_code_challenge;
