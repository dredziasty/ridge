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

#[test]
fn matches_issuer_enforces_exact_match_without_trailing_slash() {
    let cfg = sample_config(&[]);
    assert!(cfg.matches_issuer("https://id.example.com"));

    // Trailing slash, whitespace, empty, scheme/host/port/path mismatches must fail.
    assert!(!cfg.matches_issuer("https://id.example.com/"));
    assert!(!cfg.matches_issuer(" https://id.example.com"));
    assert!(!cfg.matches_issuer("https://id.example.com "));
    assert!(!cfg.matches_issuer(""));
    assert!(!cfg.matches_issuer("http://id.example.com"));
    assert!(!cfg.matches_issuer("https://ID.EXAMPLE.COM"));
    assert!(!cfg.matches_issuer("https://evil.example.com"));
    assert!(!cfg.matches_issuer("https://id.example.com:8443"));
    assert!(!cfg.matches_issuer("https://id.example.com/extra"));

    // Even if config holds a trailing slash, comparison still targets the normalized issuer.
    let mut cfg_with_slash = sample_config(&[]);
    cfg_with_slash.oidc_issuer_url = "https://id.example.com/".into();
    assert!(cfg_with_slash.matches_issuer("https://id.example.com"));
    assert!(!cfg_with_slash.matches_issuer("https://id.example.com/"));
}
