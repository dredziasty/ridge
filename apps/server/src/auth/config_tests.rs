use super::*;

fn sample_config(allowed: &[&str]) -> AuthConfig {
    AuthConfig {
        oidc_issuer_url: "https://id.example.com".into(),
        oidc_client_id: "ridge".into(),
        oidc_client_secret: None,
        oidc_redirect_uri: "https://ridge.example.com/api/auth/callback".into(),
        mobile_redirect_uris: [DEFAULT_MOBILE_REDIRECT_URI.to_string()]
            .into_iter()
            .collect(),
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

    assert!(!cfg.matches_issuer("https://id.example.com/"));
    assert!(!cfg.matches_issuer(" https://id.example.com"));
    assert!(!cfg.matches_issuer("https://id.example.com "));
    assert!(!cfg.matches_issuer(""));
    assert!(!cfg.matches_issuer("http://id.example.com"));
    assert!(!cfg.matches_issuer("https://ID.EXAMPLE.COM"));
    assert!(!cfg.matches_issuer("https://evil.example.com"));
    assert!(!cfg.matches_issuer("https://id.example.com:8443"));
    assert!(!cfg.matches_issuer("https://id.example.com/extra"));

    let mut cfg_with_slash = sample_config(&[]);
    cfg_with_slash.oidc_issuer_url = "https://id.example.com/".into();
    assert!(cfg_with_slash.matches_issuer("https://id.example.com"));
    assert!(!cfg_with_slash.matches_issuer("https://id.example.com/"));
}

#[test]
fn mobile_redirect_uri_allowlist_defaults_and_rejects_wildcards() {
    let default_set = parse_mobile_redirect_uris(None).unwrap();
    assert!(default_set.contains("ridge://auth/callback"));
    assert!(default_set.contains("ridge-dev://auth/callback"));
    assert_eq!(default_set.len(), 2);

    let restricted = parse_mobile_redirect_uris(Some("ridge://auth/callback")).unwrap();
    assert!(restricted.contains("ridge://auth/callback"));
    assert!(!restricted.contains("ridge-dev://auth/callback"));
    assert_eq!(restricted.len(), 1);

    let multi = parse_mobile_redirect_uris(Some(
        "ridge://auth/callback, https://ridge.example.com/mobile/callback",
    ))
    .unwrap();
    assert!(multi.contains("ridge://auth/callback"));
    assert!(multi.contains("https://ridge.example.com/mobile/callback"));

    assert!(parse_mobile_redirect_uris(Some("ridge://auth/*")).is_err());
    assert!(parse_mobile_redirect_uris(Some("https://*.example.com/callback")).is_err());
    assert!(parse_mobile_redirect_uris(Some("javascript://alert(1)")).is_err());
    assert!(parse_mobile_redirect_uris(Some("ridge://auth/callback?foo=1")).is_err());
    assert!(parse_mobile_redirect_uris(Some("ridge://auth/callback#frag")).is_err());
    assert!(parse_mobile_redirect_uris(Some("not-a-uri")).is_err());

    let cfg = sample_config(&[]);
    assert!(cfg.is_allowed_mobile_redirect_uri("ridge://auth/callback"));
    assert!(!cfg.is_allowed_mobile_redirect_uri("ridge://auth/callback/"));
    assert!(!cfg.is_allowed_mobile_redirect_uri("ridge://auth/callback?extra=1"));
    assert!(!cfg.is_allowed_mobile_redirect_uri("evil://auth/callback"));
    assert!(!cfg.is_allowed_mobile_redirect_uri(""));
}
