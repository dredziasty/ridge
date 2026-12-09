use super::super::{config::AuthConfig, error::AuthError};

pub const OIDC_TX_TTL_SECS: i64 = 600;

pub struct StartedLogin {
    pub auth_url: String,
    pub tx_token: String,
}

pub enum StartLoginOutcome {
    Started(StartedLogin),
    OidcUnavailable,
}

pub fn validate_login_issuer(config: &AuthConfig, iss: Option<&str>) -> Result<(), AuthError> {
    if let Some(provided) = iss
        && !config.matches_issuer(provided)
    {
        tracing::warn!(
            provided_iss = provided,
            "Rejected OIDC login initiation with mismatched issuer"
        );
        return Err(AuthError::InvalidIssuer);
    }
    Ok(())
}
