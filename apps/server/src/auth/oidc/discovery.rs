use super::super::error::AuthError;
use jsonwebtoken::jwk::JwkSet;
use serde::Deserialize;

#[derive(Debug, Clone, Deserialize)]
pub struct OidcDiscovery {
    pub issuer: String,
    pub authorization_endpoint: String,
    pub token_endpoint: String,
    pub jwks_uri: String,
    #[serde(default)]
    pub userinfo_endpoint: Option<String>,
    #[serde(default)]
    pub end_session_endpoint: Option<String>,
}

pub(super) async fn fetch_discovery_doc(
    http: &reqwest::Client,
    issuer_url: &str,
) -> Result<OidcDiscovery, AuthError> {
    let url = format!("{issuer_url}/.well-known/openid-configuration");
    let resp = http
        .get(&url)
        .send()
        .await
        .map_err(|err| AuthError::Internal(format!("OIDC discovery request failed: {err}")))?;

    if !resp.status().is_success() {
        return Err(AuthError::Internal(format!(
            "OIDC discovery returned HTTP {}",
            resp.status()
        )));
    }

    let doc: OidcDiscovery = resp
        .json()
        .await
        .map_err(|err| AuthError::Internal(format!("Invalid OIDC discovery JSON: {err}")))?;

    if doc.issuer.trim_end_matches('/') != issuer_url {
        return Err(AuthError::Internal(format!(
            "OIDC discovery issuer mismatch: expected {issuer_url}, got {}",
            doc.issuer
        )));
    }

    Ok(doc)
}

pub(super) async fn fetch_jwks_doc(
    http: &reqwest::Client,
    jwks_uri: &str,
) -> Result<JwkSet, AuthError> {
    let resp = http
        .get(jwks_uri)
        .send()
        .await
        .map_err(|err| AuthError::Internal(format!("JWKS fetch failed: {err}")))?;

    if !resp.status().is_success() {
        return Err(AuthError::Internal(format!(
            "JWKS endpoint returned HTTP {}",
            resp.status()
        )));
    }

    resp.json()
        .await
        .map_err(|err| AuthError::Internal(format!("Invalid JWKS JSON: {err}")))
}
