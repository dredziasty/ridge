use super::{
    cookies::{AuthTransport, check_csrf_headers, extract_session_token},
    error::AuthError,
    model::CurrentUser,
    service,
    state::AuthState,
};
use crate::error::ApiError;
use axum::{
    extract::{FromRequestParts, Request, State},
    http::{Method, request::Parts},
    middleware::Next,
    response::Response,
};
use std::ops::Deref;

#[derive(Debug, Clone)]
pub struct AuthUser(pub CurrentUser);

impl Deref for AuthUser {
    type Target = CurrentUser;

    fn deref(&self) -> &Self::Target {
        &self.0
    }
}

impl<S> FromRequestParts<S> for AuthUser
where
    S: Send + Sync,
{
    type Rejection = ApiError;

    async fn from_request_parts(parts: &mut Parts, _state: &S) -> Result<Self, Self::Rejection> {
        parts
            .extensions
            .get::<CurrentUser>()
            .cloned()
            .map(AuthUser)
            .ok_or_else(|| AuthError::Unauthorized("Authentication required").into())
    }
}

pub async fn require_auth(
    State(auth): State<AuthState>,
    mut req: Request,
    next: Next,
) -> Result<Response, ApiError> {
    let extracted = extract_session_token(req.headers(), auth.config.session_cookie_name());
    let is_bearer = matches!(extracted, Some((_, AuthTransport::Bearer)));

    if !is_bearer
        && matches!(
            *req.method(),
            Method::POST | Method::PUT | Method::PATCH | Method::DELETE
        )
    {
        check_csrf_headers(req.headers(), &auth.config)?;
    }

    let (raw_token, _transport) =
        extracted.ok_or(AuthError::Unauthorized("Not authenticated"))?;

    let user = service::validate_session(&auth.db, &auth.config, &raw_token).await?;

    tracing::Span::current().record("user.id", tracing::field::display(user.id));
    req.extensions_mut().insert(user);
    Ok(next.run(req).await)
}

pub async fn require_admin(req: Request, next: Next) -> Result<Response, ApiError> {
    let user = req
        .extensions()
        .get::<CurrentUser>()
        .ok_or(AuthError::Unauthorized("Authentication required"))?;

    if !user.role.is_admin() {
        return Err(AuthError::Forbidden("Administrator privileges required").into());
    }

    Ok(next.run(req).await)
}

#[cfg(test)]
#[path = "middleware_tests.rs"]
mod tests;
