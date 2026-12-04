use super::claims::extract_identity;
use super::guard::OidcGuard;
use crate::auth::error::AuthError;
use serde_json::json;

#[test]
fn extracts_identity_from_id_token_and_userinfo_fallback() {
    let id_claims = json!({
        "sub": "user-123",
        "nonce": "abc",
        "given_name": "Jan",
        "family_name": "Kowalski"
    });
    let userinfo = json!({
        "sub": "user-123",
        "preferred_username": "jkowalski",
        "groups": ["ridge-users", "ridge-admins"]
    });

    let ident = extract_identity(
        "https://id.example.com",
        &id_claims,
        Some(&userinfo),
        "groups",
    )
    .unwrap();
    assert_eq!(ident.subject, "user-123");
    assert_eq!(ident.username, "jkowalski");
    assert_eq!(ident.display_name, "Jan Kowalski");
    assert_eq!(ident.groups, vec!["ridge-users", "ridge-admins"]);
}

#[test]
fn rejects_mismatched_userinfo_subject() {
    let id_claims = json!({ "sub": "user-1" });
    let userinfo = json!({ "sub": "user-2", "groups": ["ridge-admins"] });

    let err = extract_identity(
        "https://id.example.com",
        &id_claims,
        Some(&userinfo),
        "groups",
    )
    .unwrap_err();
    assert!(matches!(err, AuthError::Unauthorized(_)));
}

#[test]
fn oidc_guard_throttles_jwks_force_refresh_and_backchannel_bursts() {
    let guard = OidcGuard::new();
    assert!(guard.try_claim_jwks_force_refresh());
    assert!(!guard.try_claim_jwks_force_refresh());

    for _ in 0..120 {
        assert!(guard.allow_backchannel_request());
    }
    assert!(!guard.allow_backchannel_request());
}
