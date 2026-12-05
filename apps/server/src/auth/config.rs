use reqwest::Url;
use std::collections::HashSet;

#[derive(Debug, Clone)]
pub struct AuthConfig {
    pub oidc_issuer_url: String,
    pub oidc_client_id: String,
    pub oidc_client_secret: Option<String>,
    pub oidc_redirect_uri: String,
    pub app_origin: Option<String>,
    pub oidc_scopes: String,
    pub oidc_groups_claim: String,
    pub oidc_admin_group: String,
    pub oidc_allowed_groups: HashSet<String>,
    pub oidc_ca_cert_path: Option<String>,
    pub cookie_secure: bool,
    pub trust_proxy: bool,
    pub session_ttl_days: i64,
    pub session_max_age_days: i64,
}

impl AuthConfig {
    pub fn from_env() -> Result<Self, String> {
        let oidc_issuer_url = required_env("RIDGE_OIDC_ISSUER_URL")?
            .trim_end_matches('/')
            .to_string();
        let oidc_client_id = required_env("RIDGE_OIDC_CLIENT_ID")?;
        let oidc_redirect_uri = required_env("RIDGE_OIDC_REDIRECT_URI")?;
        let app_origin = extract_origin(&oidc_redirect_uri);
        let default_secure = oidc_redirect_uri.starts_with("https://");

        let oidc_client_secret = std::env::var("RIDGE_OIDC_CLIENT_SECRET")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty());

        let oidc_scopes = std::env::var("RIDGE_OIDC_SCOPES")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .unwrap_or_else(|| "openid profile email groups".to_string());

        let oidc_groups_claim = std::env::var("RIDGE_OIDC_GROUPS_CLAIM")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .unwrap_or_else(|| "groups".to_string());

        let oidc_admin_group = std::env::var("RIDGE_OIDC_ADMIN_GROUP")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty())
            .unwrap_or_else(|| "ridge-admins".to_string());

        let oidc_allowed_groups: HashSet<String> = std::env::var("RIDGE_OIDC_ALLOWED_GROUPS")
            .ok()
            .map(|raw| {
                raw.split(',')
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(str::to_string)
                    .collect()
            })
            .unwrap_or_default();

        let oidc_ca_cert_path = std::env::var("RIDGE_OIDC_CA_CERT_PATH")
            .ok()
            .map(|v| v.trim().to_string())
            .filter(|v| !v.is_empty());

        let cookie_secure = parse_bool_env("RIDGE_COOKIE_SECURE", default_secure);
        let trust_proxy = parse_bool_env("RIDGE_TRUST_PROXY", false);
        let session_ttl_days = std::env::var("RIDGE_SESSION_TTL_DAYS")
            .ok()
            .and_then(|v| v.trim().parse::<i64>().ok())
            .unwrap_or(30)
            .clamp(1, 365);
        let session_max_age_days = std::env::var("RIDGE_SESSION_MAX_AGE_DAYS")
            .ok()
            .and_then(|v| v.trim().parse::<i64>().ok())
            .unwrap_or(90)
            .clamp(session_ttl_days, 365);

        Ok(Self {
            oidc_issuer_url,
            oidc_client_id,
            oidc_client_secret,
            oidc_redirect_uri,
            app_origin,
            oidc_scopes,
            oidc_groups_claim,
            oidc_admin_group,
            oidc_allowed_groups,
            oidc_ca_cert_path,
            cookie_secure,
            trust_proxy,
            session_ttl_days,
            session_max_age_days,
        })
    }

    pub fn matches_issuer(&self, iss: &str) -> bool {
        iss == self.oidc_issuer_url.trim_end_matches('/')
    }

    pub fn is_admin(&self, groups: &[String]) -> bool {
        groups.iter().any(|g| g == &self.oidc_admin_group)
    }

    pub fn is_allowed(&self, groups: &[String]) -> bool {
        if self.is_admin(groups) {
            return true;
        }
        if self.oidc_allowed_groups.is_empty() {
            return true;
        }
        groups.iter().any(|g| self.oidc_allowed_groups.contains(g))
    }

    pub fn session_ttl_secs(&self) -> i64 {
        self.session_ttl_days * 24 * 3600
    }

    pub fn session_max_age_secs(&self) -> i64 {
        self.session_max_age_days * 24 * 3600
    }

    pub fn session_cookie_name(&self) -> &'static str {
        if self.cookie_secure {
            "__Host-ridge_session"
        } else {
            "ridge_session"
        }
    }

    pub fn oidc_tx_cookie_name(&self) -> &'static str {
        if self.cookie_secure {
            "__Host-ridge_oidc_tx"
        } else {
            "ridge_oidc_tx"
        }
    }
}

pub fn extract_origin(raw: &str) -> Option<String> {
    let url = Url::parse(raw.trim()).ok()?;
    let scheme = url.scheme();
    if !matches!(scheme, "http" | "https") {
        return None;
    }
    let host = url.host_str()?;
    let origin = match url.port() {
        Some(port) => format!("{scheme}://{host}:{port}"),
        None => format!("{scheme}://{host}"),
    };
    Some(origin.to_ascii_lowercase())
}

fn required_env(key: &str) -> Result<String, String> {
    std::env::var(key)
        .ok()
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty())
        .ok_or_else(|| format!("{key} must be set in .env or environment"))
}

fn parse_bool_env(key: &str, default: bool) -> bool {
    std::env::var(key)
        .ok()
        .map(|v| {
            matches!(
                v.trim().to_ascii_lowercase().as_str(),
                "1" | "true" | "yes" | "on"
            )
        })
        .unwrap_or(default)
}

#[cfg(test)]
#[path = "config_tests.rs"]
mod tests;
