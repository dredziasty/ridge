use super::{
    config::{AuthConfig, extract_origin},
    error::AuthError,
};
use crate::error::ApiError;
use axum::{
    http::{HeaderMap, HeaderValue, StatusCode, header},
    response::{IntoResponse, Response},
};
use reqwest::Url;

pub fn redirect_found(location: &str, mut headers: HeaderMap) -> Result<Response, ApiError> {
    let loc = HeaderValue::from_str(location)
        .map_err(|err| AuthError::Internal(format!("Invalid redirect Location header: {err}")))?;
    headers.insert(header::LOCATION, loc);
    Ok((StatusCode::FOUND, headers).into_response())
}

pub fn build_mobile_redirect_url(
    redirect_uri: &str,
    param_key: &str,
    param_value: &str,
) -> Result<String, AuthError> {
    let mut url = Url::parse(redirect_uri).map_err(|err| {
        AuthError::Internal(format!("Invalid mobile redirect_uri '{redirect_uri}': {err}"))
    })?;
    url.query_pairs_mut().append_pair(param_key, param_value);
    Ok(url.into())
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AuthTransport {
    Bearer,
    Cookie,
}

pub fn extract_bearer_token(headers: &HeaderMap) -> Option<String> {
    let raw = headers.get(header::AUTHORIZATION)?.to_str().ok()?;
    let trimmed = raw.trim();
    let (scheme, rest) = trimmed.split_once(char::is_whitespace)?;
    if !scheme.eq_ignore_ascii_case("bearer") {
        return None;
    }
    let token = rest.trim();
    if token.is_empty() || token.chars().any(|c| c.is_control() || c.is_whitespace()) {
        return None;
    }
    Some(token.to_string())
}

pub fn extract_session_token(
    headers: &HeaderMap,
    cookie_name: &str,
) -> Option<(String, AuthTransport)> {
    if let Some(bearer) = extract_bearer_token(headers) {
        return Some((bearer, AuthTransport::Bearer));
    }
    extract_cookie(headers, cookie_name).map(|cookie| (cookie, AuthTransport::Cookie))
}

pub fn extract_cookie(headers: &HeaderMap, name: &str) -> Option<String> {
    for val in headers.get_all(header::COOKIE) {
        let Ok(raw) = val.to_str() else {
            continue;
        };
        for part in raw.split(';') {
            let trimmed = part.trim();
            if let Some((k, v)) = trimmed.split_once('=')
                && k.trim() == name
            {
                let value = v.trim();
                if !value.is_empty() {
                    return Some(value.to_string());
                }
            }
        }
    }
    None
}

pub fn is_request_secure(headers: &HeaderMap, cfg: &AuthConfig) -> bool {
    if cfg.cookie_secure {
        return true;
    }
    if cfg.trust_proxy
        && let Some(proto) = headers
            .get("x-forwarded-proto")
            .and_then(|v| v.to_str().ok())
    {
        // Use the rightmost entry appended by the trusted reverse proxy.
        return proto
            .split(',')
            .next_back()
            .is_some_and(|p| p.trim().eq_ignore_ascii_case("https"));
    }
    false
}

pub const CSRF_HEADER_NAME: &str = "x-requested-with";
pub const CSRF_HEADER_VALUE: &str = "ridge";

pub fn check_csrf_headers(headers: &HeaderMap, cfg: &AuthConfig) -> Result<(), AuthError> {
    let mut verified_signal = false;

    if let Some(fetch_site) = headers
        .get("sec-fetch-site")
        .and_then(|v| v.to_str().ok())
    {
        if !fetch_site.eq_ignore_ascii_case("same-origin") {
            return Err(AuthError::Forbidden("Cross-origin mutating request blocked"));
        }
        verified_signal = true;
    }

    if let Some(expected_origin) = cfg.app_origin.as_deref() {
        if let Some(origin_raw) = headers.get(header::ORIGIN).and_then(|v| v.to_str().ok()) {
            let valid =
                extract_origin(origin_raw).is_some_and(|origin| origin == expected_origin);
            if !valid {
                return Err(AuthError::Forbidden("Invalid request origin"));
            }
            verified_signal = true;
        } else if let Some(referer_raw) =
            headers.get(header::REFERER).and_then(|v| v.to_str().ok())
        {
            let valid =
                extract_origin(referer_raw).is_some_and(|origin| origin == expected_origin);
            if !valid {
                return Err(AuthError::Forbidden("Invalid request referer"));
            }
            verified_signal = true;
        }
    }

    if headers
        .get(CSRF_HEADER_NAME)
        .and_then(|v| v.to_str().ok())
        .map(str::trim)
        == Some(CSRF_HEADER_VALUE)
    {
        verified_signal = true;
    }

    if !verified_signal {
        return Err(AuthError::Forbidden("Missing CSRF protection headers"));
    }

    Ok(())
}

pub fn build_cookie(
    name: &str,
    value: &str,
    max_age_secs: i64,
    secure: bool,
    path: &str,
) -> Result<HeaderValue, AuthError> {
    let mut s = format!("{name}={value}; Path={path}; HttpOnly; SameSite=Lax; Max-Age={max_age_secs}");
    if secure {
        s.push_str("; Secure");
    }
    HeaderValue::from_str(&s)
        .map_err(|err| AuthError::Internal(format!("Invalid Set-Cookie header: {err}")))
}

pub fn build_clear_cookie(name: &str, secure: bool, path: &str) -> Result<HeaderValue, AuthError> {
    build_cookie(name, "", 0, secure, path)
}

/// Ensures post-login redirects stay strictly on the local origin (no open redirects).
pub fn sanitize_return_to(raw: Option<&str>) -> String {
    let Some(candidate) = raw.map(str::trim) else {
        return "/".to_string();
    };
    if !candidate.starts_with('/')
        || candidate.starts_with("//")
        || candidate.starts_with("/\\")
        || candidate.contains('\r')
        || candidate.contains('\n')
        || candidate.chars().any(|c| c.is_control())
    {
        return "/".to_string();
    }
    candidate.to_string()
}

#[cfg(test)]
#[path = "cookies_tests.rs"]
mod tests;
