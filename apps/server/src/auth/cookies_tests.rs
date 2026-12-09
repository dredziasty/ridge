use super::*;
use crate::auth::config::DEFAULT_MOBILE_REDIRECT_URI;

#[test]
fn extracts_named_cookie_from_multiple_headers() {
    let mut headers = HeaderMap::new();
    headers.append(header::COOKIE, HeaderValue::from_static("foo=bar; other=1"));
    headers.append(
        header::COOKIE,
        HeaderValue::from_static("ridge_session=abc123; theme=dark"),
    );

    assert_eq!(
        extract_cookie(&headers, "ridge_session").as_deref(),
        Some("abc123")
    );
    assert_eq!(extract_cookie(&headers, "missing"), None);
}

#[test]
fn extracts_bearer_token_and_prefers_bearer_over_cookie() {
    let mut headers = HeaderMap::new();
    headers.insert(
        header::AUTHORIZATION,
        HeaderValue::from_static("Bearer tok_123"),
    );
    headers.insert(
        header::COOKIE,
        HeaderValue::from_static("ridge_session=cookie_tok"),
    );
    assert_eq!(extract_bearer_token(&headers).as_deref(), Some("tok_123"));
    assert_eq!(
        extract_session_token(&headers, "ridge_session"),
        Some(("tok_123".into(), AuthTransport::Bearer))
    );

    // Case-insensitive Bearer scheme
    let mut lower = HeaderMap::new();
    lower.insert(
        header::AUTHORIZATION,
        HeaderValue::from_static("bearer   lower_tok  "),
    );
    assert_eq!(extract_bearer_token(&lower).as_deref(), Some("lower_tok"));

    // Invalid or non-Bearer Authorization headers return None
    for bad in ["Basic dXNlcjpwYXNz", "Bearer ", "Bearer a b", ""] {
        let mut h = HeaderMap::new();
        h.insert(header::AUTHORIZATION, HeaderValue::from_str(bad).unwrap());
        assert_eq!(extract_bearer_token(&h), None, "raw={bad:?}");
    }

    // Cookie fallback when no Bearer token
    let mut cookie_only = HeaderMap::new();
    cookie_only.insert(
        header::COOKIE,
        HeaderValue::from_static("ridge_session=cookie_tok"),
    );
    assert_eq!(
        extract_session_token(&cookie_only, "ridge_session"),
        Some(("cookie_tok".into(), AuthTransport::Cookie))
    );
}

#[test]
fn builds_secure_and_insecure_cookies() {
    let secure = build_cookie("__Host-ridge_session", "tok", 3600, true, "/").unwrap();
    assert_eq!(
        secure.to_str().unwrap(),
        "__Host-ridge_session=tok; Path=/; HttpOnly; SameSite=Lax; Max-Age=3600; Secure"
    );

    let cleared = build_clear_cookie("ridge_session", false, "/").unwrap();
    assert_eq!(
        cleared.to_str().unwrap(),
        "ridge_session=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0"
    );
}

#[test]
fn sanitizes_return_to_against_open_redirects() {
    assert_eq!(sanitize_return_to(None), "/");
    assert_eq!(sanitize_return_to(Some("/studio/123")), "/studio/123");
    assert_eq!(
        sanitize_return_to(Some("/admin?tab=users")),
        "/admin?tab=users"
    );
    assert_eq!(sanitize_return_to(Some("https://evil.example")), "/");
    assert_eq!(sanitize_return_to(Some("//evil.example/path")), "/");
    assert_eq!(sanitize_return_to(Some("/\\evil.example")), "/");
    assert_eq!(sanitize_return_to(Some("/ok\r\nInjected: 1")), "/");
}

#[test]
fn enforces_origin_and_same_origin_csrf_headers() {
    let cfg = AuthConfig {
        oidc_issuer_url: "https://id.example.com".into(),
        oidc_client_id: "ridge".into(),
        oidc_client_secret: None,
        oidc_redirect_uri: "https://app.example.com/api/auth/callback".into(),
        mobile_redirect_uris: [DEFAULT_MOBILE_REDIRECT_URI.to_string()]
            .into_iter()
            .collect(),
        app_origin: Some("https://app.example.com".into()),
        oidc_scopes: "openid profile groups".into(),
        oidc_groups_claim: "groups".into(),
        oidc_admin_group: "ridge-admins".into(),
        oidc_allowed_groups: Default::default(),
        oidc_ca_cert_path: None,
        cookie_secure: true,
        trust_proxy: true,
        session_ttl_days: 30,
        session_max_age_days: 90,
    };

    let mut ok = HeaderMap::new();
    ok.insert("sec-fetch-site", HeaderValue::from_static("same-origin"));
    ok.insert(
        header::ORIGIN,
        HeaderValue::from_static("https://app.example.com"),
    );
    assert!(check_csrf_headers(&ok, &cfg).is_ok());

    let mut same_site = ok.clone();
    same_site.insert("sec-fetch-site", HeaderValue::from_static("same-site"));
    assert!(check_csrf_headers(&same_site, &cfg).is_err());

    let mut bad_origin = ok.clone();
    bad_origin.insert(
        header::ORIGIN,
        HeaderValue::from_static("https://evil.example.com"),
    );
    assert!(check_csrf_headers(&bad_origin, &cfg).is_err());

    let empty = HeaderMap::new();
    assert!(check_csrf_headers(&empty, &cfg).is_err());

    let mut xrw_only = HeaderMap::new();
    xrw_only.insert(CSRF_HEADER_NAME, HeaderValue::from_static(CSRF_HEADER_VALUE));
    assert!(check_csrf_headers(&xrw_only, &cfg).is_ok());
}
