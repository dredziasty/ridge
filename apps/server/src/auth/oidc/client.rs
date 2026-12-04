use super::{
    claims::{OidcIdentity, extract_identity},
    discovery::{OidcDiscovery, fetch_discovery_doc, fetch_jwks_doc},
    guard::OidcGuard,
    jwt::{
        find_matching_jwk, is_allowed_asymmetric_alg, verify_id_token_with_jwk,
        verify_logout_token_with_jwk,
    },
};
use crate::auth::{config::AuthConfig, error::AuthError};
use jsonwebtoken::{decode_header, jwk::JwkSet};
use moka::future::Cache;
use reqwest::Url;
use serde::Deserialize;
use serde_json::Value;
use std::time::Duration;

#[derive(Debug, Deserialize)]
struct TokenResponse {
    access_token: Option<String>,
    id_token: Option<String>,
}

pub struct OidcClient {
    config: AuthConfig,
    http: reqwest::Client,
    discovery_cache: Cache<&'static str, OidcDiscovery>,
    jwks_cache: Cache<&'static str, JwkSet>,
    logout_jti_cache: Cache<String, ()>,
    guard: OidcGuard,
}

impl OidcClient {
    pub fn new(config: AuthConfig) -> Self {
        let mut builder = reqwest::Client::builder().timeout(Duration::from_secs(15));

        if let Some(ca_path) = config.oidc_ca_cert_path.as_deref() {
            let pem = std::fs::read(ca_path).unwrap_or_else(|err| {
                panic!("Failed to read RIDGE_OIDC_CA_CERT_PATH ({ca_path}): {err}")
            });
            let cert = reqwest::Certificate::from_pem(&pem).unwrap_or_else(|err| {
                panic!("Invalid PEM certificate in RIDGE_OIDC_CA_CERT_PATH ({ca_path}): {err}")
            });
            builder = builder.add_root_certificate(cert);
        }

        let http = builder
            .build()
            .expect("Failed to initialize OIDC HTTP client");

        Self {
            config,
            http,
            discovery_cache: Cache::builder()
                .time_to_live(Duration::from_secs(3600))
                .max_capacity(2)
                .build(),
            jwks_cache: Cache::builder()
                .time_to_live(Duration::from_secs(3600))
                .max_capacity(2)
                .build(),
            logout_jti_cache: Cache::builder()
                .time_to_live(Duration::from_secs(300))
                .max_capacity(10_000)
                .build(),
            guard: OidcGuard::new(),
        }
    }

    pub async fn discover(&self) -> Result<OidcDiscovery, AuthError> {
        if let Some(cached) = self.discovery_cache.get(&"discovery").await {
            return Ok(cached);
        }
        let doc = fetch_discovery_doc(&self.http, &self.config.oidc_issuer_url).await?;
        self.discovery_cache.insert("discovery", doc.clone()).await;
        Ok(doc)
    }

    async fn fetch_jwks(&self, jwks_uri: &str, force_refresh: bool) -> Result<JwkSet, AuthError> {
        if !force_refresh
            && let Some(cached) = self.jwks_cache.get(&"jwks").await
        {
            return Ok(cached);
        }
        let jwks = fetch_jwks_doc(&self.http, jwks_uri).await?;
        self.jwks_cache.insert("jwks", jwks.clone()).await;
        Ok(jwks)
    }

    async fn resolve_jwk(
        &self,
        jwks_uri: &str,
        kid: Option<&str>,
    ) -> Result<jsonwebtoken::jwk::Jwk, AuthError> {
        let jwks = self.fetch_jwks(jwks_uri, false).await?;
        if let Some(key) = find_matching_jwk(&jwks, kid) {
            return Ok(key.clone());
        }
        if !self.guard.try_claim_jwks_force_refresh() {
            return Err(AuthError::Oidc("No matching JWK found".into()));
        }
        let refreshed = self.fetch_jwks(jwks_uri, true).await?;
        find_matching_jwk(&refreshed, kid)
            .cloned()
            .ok_or_else(|| AuthError::Oidc("No matching JWK found".into()))
    }

    pub async fn build_authorization_url(
        &self,
        state: &str,
        nonce: &str,
        code_challenge: &str,
    ) -> Result<String, AuthError> {
        let discovery = self.discover().await?;
        let mut url = Url::parse(&discovery.authorization_endpoint).map_err(|err| {
            AuthError::Internal(format!("Invalid authorization_endpoint URL: {err}"))
        })?;

        url.query_pairs_mut()
            .append_pair("response_type", "code")
            .append_pair("client_id", &self.config.oidc_client_id)
            .append_pair("redirect_uri", &self.config.oidc_redirect_uri)
            .append_pair("scope", &self.config.oidc_scopes)
            .append_pair("state", state)
            .append_pair("nonce", nonce)
            .append_pair("code_challenge", code_challenge)
            .append_pair("code_challenge_method", "S256");

        Ok(url.into())
    }

    pub async fn end_session_endpoint(&self) -> Option<String> {
        let raw = self
            .discover()
            .await
            .ok()
            .and_then(|d| d.end_session_endpoint)?;
        let Ok(mut url) = Url::parse(&raw) else {
            return Some(raw);
        };
        if let Some(origin) = self.config.app_origin.as_deref() {
            url.query_pairs_mut()
                .append_pair("post_logout_redirect_uri", &format!("{origin}/"));
        }
        Some(url.into())
    }

    pub async fn exchange_and_verify(
        &self,
        code: &str,
        pkce_verifier: &str,
        expected_nonce: &str,
    ) -> Result<OidcIdentity, AuthError> {
        let discovery = self.discover().await?;

        let mut form: Vec<(&str, &str)> = vec![
            ("grant_type", "authorization_code"),
            ("code", code),
            ("redirect_uri", &self.config.oidc_redirect_uri),
            ("client_id", &self.config.oidc_client_id),
            ("code_verifier", pkce_verifier),
        ];
        if let Some(secret) = self.config.oidc_client_secret.as_deref() {
            form.push(("client_secret", secret));
        }

        let token_resp = self
            .http
            .post(&discovery.token_endpoint)
            .form(&form)
            .send()
            .await
            .map_err(|err| AuthError::Internal(format!("OIDC token exchange failed: {err}")))?;

        if !token_resp.status().is_success() {
            let status = token_resp.status();
            let body = token_resp.text().await.unwrap_or_default();
            tracing::warn!(%status, body = %body, "OIDC token endpoint rejected authorization code");
            return Err(AuthError::Unauthorized("OIDC token exchange failed"));
        }

        let tokens: TokenResponse = token_resp
            .json()
            .await
            .map_err(|err| AuthError::Internal(format!("Invalid token response JSON: {err}")))?;

        let id_token = tokens
            .id_token
            .as_deref()
            .ok_or(AuthError::Unauthorized("OIDC response missing id_token"))?;

        let claims = self
            .verify_id_token(&discovery, id_token, expected_nonce)
            .await?;

        let mut identity = extract_identity(
            &discovery.issuer,
            &claims,
            None,
            &self.config.oidc_groups_claim,
        )?;

        let groups_present_in_id_token = claims.get(&self.config.oidc_groups_claim).is_some();
        let username_present = claims
            .get("preferred_username")
            .and_then(Value::as_str)
            .is_some_and(|s| !s.trim().is_empty());

        if (!groups_present_in_id_token || !username_present)
            && let (Some(userinfo_url), Some(access_token)) = (
                discovery.userinfo_endpoint.as_deref(),
                tokens.access_token.as_deref(),
            )
            && let Ok(userinfo) = self.fetch_userinfo(userinfo_url, access_token).await
            && let Ok(merged) = extract_identity(
                &discovery.issuer,
                &claims,
                Some(&userinfo),
                &self.config.oidc_groups_claim,
            )
        {
            identity = merged;
        }

        Ok(identity)
    }

    async fn verify_id_token(
        &self,
        discovery: &OidcDiscovery,
        id_token: &str,
        expected_nonce: &str,
    ) -> Result<Value, AuthError> {
        let header = decode_header(id_token)
            .map_err(|err| AuthError::Oidc(format!("Invalid ID token header: {err}")))?;

        if !is_allowed_asymmetric_alg(header.alg) {
            return Err(AuthError::Oidc(format!(
                "Disallowed ID token algorithm: {:?}",
                header.alg
            )));
        }

        let jwk = self
            .resolve_jwk(&discovery.jwks_uri, header.kid.as_deref())
            .await?;

        verify_id_token_with_jwk(
            id_token,
            &jwk,
            header.alg,
            &discovery.issuer,
            &self.config.oidc_client_id,
            expected_nonce,
        )
    }

    pub async fn verify_logout_token(
        &self,
        logout_token: &str,
    ) -> Result<(String, String), AuthError> {
        if !self.guard.allow_backchannel_request() {
            return Err(AuthError::Oidc("Back-channel logout rate limit exceeded".into()));
        }
        let discovery = self.discover().await?;
        let header = decode_header(logout_token)
            .map_err(|err| AuthError::Oidc(format!("Invalid logout_token header: {err}")))?;

        if !is_allowed_asymmetric_alg(header.alg) {
            return Err(AuthError::Oidc(format!(
                "Disallowed logout_token algorithm: {:?}",
                header.alg
            )));
        }

        if header.typ.as_deref() != Some("logout+jwt") {
            return Err(AuthError::Oidc(
                "logout_token header must have typ=logout+jwt".into(),
            ));
        }

        let jwk = self
            .resolve_jwk(&discovery.jwks_uri, header.kid.as_deref())
            .await?;

        let (sub, jti) = verify_logout_token_with_jwk(
            logout_token,
            &jwk,
            header.alg,
            &discovery.issuer,
            &self.config.oidc_client_id,
        )?;
        if self.logout_jti_cache.get(&jti).await.is_some() {
            return Err(AuthError::Oidc("logout_token jti replay detected".into()));
        }
        self.logout_jti_cache.insert(jti, ()).await;

        Ok((discovery.issuer, sub))
    }

    async fn fetch_userinfo(
        &self,
        userinfo_url: &str,
        access_token: &str,
    ) -> Result<Value, AuthError> {
        let resp = self
            .http
            .get(userinfo_url)
            .bearer_auth(access_token)
            .send()
            .await
            .map_err(|err| AuthError::Internal(format!("OIDC userinfo request failed: {err}")))?;

        if !resp.status().is_success() {
            return Err(AuthError::Internal(format!(
                "OIDC userinfo returned HTTP {}",
                resp.status()
            )));
        }

        resp.json()
            .await
            .map_err(|err| AuthError::Internal(format!("Invalid OIDC userinfo JSON: {err}")))
    }
}
