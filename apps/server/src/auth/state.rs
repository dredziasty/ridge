use super::{
    config::AuthConfig,
    model::{AuthLifecycleHook, OnAdminLoginHook},
    oidc::OidcClient,
};
use sqlx::PgPool;
use std::sync::Arc;

#[derive(Clone)]
pub struct AuthState {
    pub db: PgPool,
    pub config: AuthConfig,
    pub oidc: Arc<OidcClient>,
    pub on_admin_login: Option<OnAdminLoginHook>,
    pub on_lifecycle: Option<AuthLifecycleHook>,
}
