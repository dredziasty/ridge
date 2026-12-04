use crate::auth::error::AuthError;
use jsonwebtoken::{
    Algorithm, DecodingKey, Validation, decode,
    jwk::{Jwk, JwkSet, PublicKeyUse},
};
use serde_json::Value;

const BACKCHANNEL_LOGOUT_EVENT: &str = "http://schemas.openid.net/event/backchannel-logout";

pub(super) fn is_allowed_asymmetric_alg(alg: Algorithm) -> bool {
    matches!(
        alg,
        Algorithm::RS256
            | Algorithm::RS384
            | Algorithm::RS512
            | Algorithm::PS256
            | Algorithm::PS384
            | Algorithm::PS512
            | Algorithm::ES256
            | Algorithm::ES384
            | Algorithm::EdDSA
    )
}

pub(super) fn find_matching_jwk<'a>(jwks: &'a JwkSet, kid: Option<&str>) -> Option<&'a Jwk> {
    if let Some(kid) = kid {
        return jwks.find(kid);
    }
    if jwks.keys.len() == 1 {
        return jwks.keys.first();
    }
    None
}

fn validate_jwk_for_sig(jwk: &Jwk, alg: Algorithm) -> Result<(), String> {
    if let Some(use_) = &jwk.common.public_key_use
        && *use_ != PublicKeyUse::Signature
    {
        return Err("JWK is not intended for signatures".into());
    }
    if let Some(jwk_alg) = &jwk.common.key_algorithm {
        let expected = format!("{alg:?}");
        if jwk_alg.to_string() != expected {
            return Err(format!(
                "JWK alg {jwk_alg} does not match token alg {expected}"
            ));
        }
    }
    Ok(())
}

pub(super) fn verify_id_token_with_jwk(
    id_token: &str,
    jwk: &Jwk,
    alg: Algorithm,
    expected_issuer: &str,
    expected_client_id: &str,
    expected_nonce: &str,
) -> Result<Value, AuthError> {
    if !is_allowed_asymmetric_alg(alg) {
        return Err(AuthError::Unauthorized("Disallowed JWT algorithm"));
    }
    validate_jwk_for_sig(jwk, alg).map_err(AuthError::Oidc)?;

    let key =
        DecodingKey::from_jwk(jwk).map_err(|err| AuthError::Oidc(format!("Invalid JWK: {err}")))?;

    let mut validation = Validation::new(alg);
    validation.set_issuer(&[expected_issuer]);
    validation.set_audience(&[expected_client_id]);
    validation.validate_exp = true;
    validation.leeway = 60;

    let token_data = decode::<Value>(id_token, &key, &validation)
        .map_err(|err| AuthError::Oidc(format!("ID token verification failed: {err}")))?;

    let claims = token_data.claims;
    let nonce = claims.get("nonce").and_then(Value::as_str);
    if nonce != Some(expected_nonce) {
        return Err(AuthError::Unauthorized("ID token nonce mismatch"));
    }

    Ok(claims)
}

pub(super) fn verify_logout_token_with_jwk(
    logout_token: &str,
    jwk: &Jwk,
    alg: Algorithm,
    expected_issuer: &str,
    expected_client_id: &str,
) -> Result<(String, String), AuthError> {
    if !is_allowed_asymmetric_alg(alg) {
        return Err(AuthError::Oidc("Disallowed JWT algorithm".into()));
    }
    validate_jwk_for_sig(jwk, alg).map_err(AuthError::Oidc)?;

    let key =
        DecodingKey::from_jwk(jwk).map_err(|err| AuthError::Oidc(format!("Invalid JWK: {err}")))?;

    let mut validation = Validation::new(alg);
    validation.set_issuer(&[expected_issuer]);
    validation.set_audience(&[expected_client_id]);
    validation.validate_exp = true;
    validation.leeway = 60;

    let token_data = decode::<Value>(logout_token, &key, &validation)
        .map_err(|err| AuthError::Oidc(format!("logout_token verification failed: {err}")))?;

    let claims = token_data.claims;
    if claims.get("nonce").is_some() {
        return Err(AuthError::Oidc(
            "logout_token must not contain a nonce claim".into(),
        ));
    }

    let has_event = claims
        .get("events")
        .and_then(Value::as_object)
        .and_then(|events| events.get(BACKCHANNEL_LOGOUT_EVENT))
        .is_some_and(Value::is_object);
    if !has_event {
        return Err(AuthError::Oidc(
            "logout_token missing backchannel-logout event".into(),
        ));
    }

    let jti = claims
        .get("jti")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .ok_or_else(|| AuthError::Oidc("logout_token missing jti claim".into()))?;

    let sub = claims
        .get("sub")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .ok_or_else(|| AuthError::Oidc("logout_token missing sub claim".into()))?;

    Ok((sub.to_string(), jti.to_string()))
}
