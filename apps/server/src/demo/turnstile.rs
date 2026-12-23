use super::error::DemoError;
use crate::auth::crypto::constant_time_eq;
use base64::{Engine as _, engine::general_purpose::URL_SAFE_NO_PAD};
use serde::Deserialize;
use sha2::{Digest, Sha256};
use std::{net::IpAddr, time::Duration};

const TOKEN_VERSION: &str = "v1";
const MAX_COOKIE_TOKEN_LEN: usize = 256;
const MAX_TURNSTILE_TOKEN_LEN: usize = 2048;
const MAX_CLOCK_SKEW_SECS: i64 = 60;
const TURNSTILE_TIMEOUT: Duration = Duration::from_secs(5);

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DemoSessionClaims {
    pub session_id: String,
    pub issued_at: i64,
    pub expires_at: i64,
}

#[derive(Debug, Clone)]
pub struct IssuedDemoSession {
    pub cookie_value: String,
    pub claims: DemoSessionClaims,
    pub ttl_secs: u64,
}

#[derive(Debug, Deserialize)]
struct TurnstileVerifyResponse {
    success: bool,
    #[serde(default, rename = "error-codes")]
    error_codes: Vec<String>,
    #[serde(default)]
    hostname: Option<String>,
}

#[derive(Clone)]
pub struct TurnstileVerifier {
    http: reqwest::Client,
    verify_url: String,
    secret_key: Option<String>,
    expected_hostname: Option<String>,
}

impl TurnstileVerifier {
    pub fn new(
        verify_url: String,
        secret_key: Option<String>,
        expected_hostname: Option<String>,
    ) -> Self {
        let http = reqwest::Client::builder()
            .timeout(TURNSTILE_TIMEOUT)
            .build()
            .unwrap_or_else(|_| reqwest::Client::new());

        Self {
            http,
            verify_url,
            secret_key,
            expected_hostname,
        }
    }

    pub async fn verify(&self, token: &str, remote_ip: Option<IpAddr>) -> Result<(), DemoError> {
        let trimmed = token.trim();
        if trimmed.is_empty()
            || trimmed.len() > MAX_TURNSTILE_TOKEN_LEN
            || trimmed.chars().any(|c| c.is_control() || c.is_whitespace())
        {
            return Err(DemoError::InvalidInput(
                "Invalid Turnstile verification token".into(),
            ));
        }

        let secret = self
            .secret_key
            .as_deref()
            .filter(|s| !s.is_empty())
            .ok_or(DemoError::Disabled)?;

        let mut form = vec![("secret", secret.to_string()), ("response", trimmed.to_string())];
        if let Some(ip) = remote_ip {
            form.push(("remoteip", ip.to_string()));
        }

        let resp = self
            .http
            .post(&self.verify_url)
            .form(&form)
            .send()
            .await
            .map_err(|err| DemoError::TurnstileUnavailable(err.to_string()))?;

        if !resp.status().is_success() {
            return Err(DemoError::TurnstileUnavailable(format!(
                "Turnstile returned HTTP {}",
                resp.status()
            )));
        }

        let body: TurnstileVerifyResponse = resp
            .json()
            .await
            .map_err(|err| DemoError::TurnstileUnavailable(format!("Invalid JSON: {err}")))?;

        if !body.success {
            tracing::warn!(error_codes = ?body.error_codes, "Turnstile token rejected");
            return Err(DemoError::TurnstileFailed);
        }

        if let Some(expected) = self.expected_hostname.as_deref() {
            let matches = body
                .hostname
                .as_deref()
                .is_some_and(|actual| actual.eq_ignore_ascii_case(expected));
            if !matches {
                tracing::warn!(
                    expected_hostname = expected,
                    actual_hostname = ?body.hostname,
                    "Turnstile hostname mismatch"
                );
                return Err(DemoError::TurnstileFailed);
            }
        }

        Ok(())
    }
}

/// Computes RFC 2104 HMAC-SHA256 using `sha2::Sha256`.
pub fn hmac_sha256(key: &[u8], message: &[u8]) -> [u8; 32] {
    const BLOCK_SIZE: usize = 64;
    let mut k_pad = [0u8; BLOCK_SIZE];
    if key.len() > BLOCK_SIZE {
        let hashed = Sha256::digest(key);
        k_pad[..32].copy_from_slice(&hashed);
    } else {
        k_pad[..key.len()].copy_from_slice(key);
    }

    let mut ipad = [0x36u8; BLOCK_SIZE];
    let mut opad = [0x5cu8; BLOCK_SIZE];
    for i in 0..BLOCK_SIZE {
        ipad[i] ^= k_pad[i];
        opad[i] ^= k_pad[i];
    }

    let mut inner = Sha256::new();
    inner.update(ipad);
    inner.update(message);
    let inner_digest = inner.finalize();

    let mut outer = Sha256::new();
    outer.update(opad);
    outer.update(inner_digest);
    let outer_digest = outer.finalize();

    let mut out = [0u8; 32];
    out.copy_from_slice(&outer_digest);
    out
}

/// Issues a stateless, HMAC-SHA256-signed `demo_session` token (`v1.<sid>.<iat>.<exp>.<mac>`).
pub fn issue_session_token(
    secret: &[u8],
    now_unix: i64,
    ttl_secs: u64,
) -> Result<IssuedDemoSession, DemoError> {
    let mut raw_sid = [0u8; 16];
    getrandom::fill(&mut raw_sid)
        .map_err(|err| DemoError::Internal(format!("OS RNG failure: {err}")))?;
    let session_id = URL_SAFE_NO_PAD.encode(raw_sid);
    let expires_at = now_unix.saturating_add(i64::try_from(ttl_secs).unwrap_or(3600));
    let claims = DemoSessionClaims {
        session_id,
        issued_at: now_unix,
        expires_at,
    };
    let cookie_value = sign_session_claims(&claims, secret);

    Ok(IssuedDemoSession {
        cookie_value,
        claims,
        ttl_secs,
    })
}

pub fn sign_session_claims(claims: &DemoSessionClaims, secret: &[u8]) -> String {
    let payload = format!(
        "{TOKEN_VERSION}.{}.{}.{}",
        claims.session_id, claims.issued_at, claims.expires_at
    );
    let mac = hmac_sha256(secret, payload.as_bytes());
    let sig = URL_SAFE_NO_PAD.encode(mac);
    format!("{payload}.{sig}")
}

/// Verifies HMAC signature, structure, and expiration of a stateless `demo_session` token.
pub fn verify_session_token(
    token: &str,
    secret: &[u8],
    now_unix: i64,
) -> Result<DemoSessionClaims, DemoError> {
    let trimmed = token.trim();
    if trimmed.is_empty() || trimmed.len() > MAX_COOKIE_TOKEN_LEN {
        return Err(DemoError::SessionInvalid);
    }

    let (payload, sig_b64) = trimmed.rsplit_once('.').ok_or(DemoError::SessionInvalid)?;
    let sig_bytes = URL_SAFE_NO_PAD
        .decode(sig_b64)
        .map_err(|_| DemoError::SessionInvalid)?;
    if sig_bytes.len() != 32 {
        return Err(DemoError::SessionInvalid);
    }

    let expected_mac = hmac_sha256(secret, payload.as_bytes());
    if !constant_time_eq(&sig_bytes, &expected_mac) {
        return Err(DemoError::SessionInvalid);
    }

    let mut parts = payload.split('.');
    let version = parts.next().ok_or(DemoError::SessionInvalid)?;
    let session_id = parts.next().ok_or(DemoError::SessionInvalid)?;
    let iat_str = parts.next().ok_or(DemoError::SessionInvalid)?;
    let exp_str = parts.next().ok_or(DemoError::SessionInvalid)?;
    if parts.next().is_some() || version != TOKEN_VERSION {
        return Err(DemoError::SessionInvalid);
    }

    if session_id.is_empty()
        || session_id.len() > 64
        || !session_id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
    {
        return Err(DemoError::SessionInvalid);
    }

    let issued_at = iat_str
        .parse::<i64>()
        .map_err(|_| DemoError::SessionInvalid)?;
    let expires_at = exp_str
        .parse::<i64>()
        .map_err(|_| DemoError::SessionInvalid)?;

    if expires_at <= issued_at || issued_at > now_unix + MAX_CLOCK_SKEW_SECS {
        return Err(DemoError::SessionInvalid);
    }
    if now_unix >= expires_at {
        return Err(DemoError::SessionExpired);
    }

    Ok(DemoSessionClaims {
        session_id: session_id.to_string(),
        issued_at,
        expires_at,
    })
}
