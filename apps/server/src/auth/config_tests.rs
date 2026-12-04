use super::*;

fn sample_config(allowed: &[&str]) -> AuthConfig {
    AuthConfig {
        oidc_issuer_url: "https://id.example.com".into(),
        oidc_client_id: "ridge".into(),
        oidc_client_secret: None,
        oidc_redirect_uri: "https://ridge.example.com/api/auth/callback".into(),
        app_origin: Some("https://ridge.example.com".into()),
        oidc_scopes: "openid profile groups".into(),
        oidc_groups_claim: "groups".into(),
        oidc_admin_group: "ridge-admins".into(),
        oidc_allowed_groups: allowed.iter().map(|s| (*s).to_string()).collect(),
        oidc_ca_cert_path: None,
        cookie_secure: true,
        trust_proxy: true,
        session_ttl_days: 30,
        session_max_age_days: 90,
    }
}

#[test]
fn group_authorization_rules_work() {
    let restricted = sample_config(&["ridge-users"]);
    assert!(restricted.is_admin(&["ridge-admins".into()]));
    assert!(restricted.is_allowed(&["ridge-admins".into()]));
    assert!(restricted.is_allowed(&["ridge-users".into()]));
    assert!(!restricted.is_allowed(&["other-app".into()]));
    assert!(!restricted.is_allowed(&[]));

    let open_to_idp = sample_config(&[]);
    assert!(open_to_idp.is_allowed(&[]));
    assert!(!open_to_idp.is_admin(&["ridge-users".into()]));
}
