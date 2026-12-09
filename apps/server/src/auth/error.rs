use thiserror::Error;

#[derive(Debug, Error)]
pub enum AuthError {
    #[error("{0}")]
    Unauthorized(&'static str),
    #[error("{0}")]
    Forbidden(&'static str),
    #[error("Invalid OIDC issuer")]
    InvalidIssuer,
    #[error("Disallowed mobile redirect URI")]
    InvalidRedirectUri,
    #[error("{0}")]
    InvalidPkce(&'static str),
    #[error("OIDC error: {0}")]
    Oidc(String),
    #[error("Internal auth error: {0}")]
    Internal(String),
    #[error("Database error")]
    Storage(#[from] sqlx::Error),
}
