use crate::auth::{
    AuthConfig, AuthState, OidcClient, config::DEFAULT_MOBILE_REDIRECT_URI,
    cookies::redirect_found, public_router,
};
use axum::{
    Router,
    http::{HeaderMap, HeaderValue, StatusCode, header},
    routing::get,
};
use reqwest::{Url, redirect::Policy};
use serde_json::Value;
use sqlx::postgres::PgPoolOptions;
use std::sync::Arc;
use tokio::net::TcpListener;

async fn spawn_unavailable_oidc_stub() -> String {
    let stub = Router::new().route(
        "/.well-known/openid-configuration",
        get(|| async { StatusCode::SERVICE_UNAVAILABLE }),
    );
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, stub).await;
    });
    format!("http://{addr}")
}

async fn spawn_auth_test_server(issuer_url: String) -> String {
    let config = AuthConfig {
        oidc_issuer_url: issuer_url,
        oidc_client_id: "ridge".into(),
        oidc_client_secret: None,
        oidc_redirect_uri: "http://localhost:5173/api/auth/callback".into(),
        mobile_redirect_uris: [DEFAULT_MOBILE_REDIRECT_URI.to_string()]
            .into_iter()
            .collect(),
        app_origin: Some("http://localhost:5173".into()),
        oidc_scopes: "openid profile groups".into(),
        oidc_groups_claim: "groups".into(),
        oidc_admin_group: "ridge-admins".into(),
        oidc_allowed_groups: Default::default(),
        oidc_ca_cert_path: None,
        cookie_secure: false,
        trust_proxy: false,
        session_ttl_days: 30,
        session_max_age_days: 90,
    };

    let db = PgPoolOptions::new()
        .connect_lazy("postgres://ridge:ridge@127.0.0.1:1/ridge")
        .unwrap();
    let oidc = Arc::new(OidcClient::new(config.clone()));
    let state = AuthState {
        db,
        config,
        oidc,
        on_admin_login: None,
        on_lifecycle: None,
    };

    let app = public_router::<AuthState>().with_state(state);
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    format!("http://{addr}")
}

fn no_redirect_client() -> reqwest::Client {
    reqwest::Client::builder()
        .redirect(Policy::none())
        .build()
        .unwrap()
}

#[test]
fn redirect_found_returns_302_and_preserves_headers() {
    let mut headers = HeaderMap::new();
    headers.append(
        header::SET_COOKIE,
        HeaderValue::from_static("ridge_oidc_tx=abc; Path=/; HttpOnly"),
    );

    let resp = redirect_found("https://id.example.com/oauth/authorize", headers).unwrap();
    assert_eq!(resp.status(), StatusCode::FOUND);
    assert_eq!(
        resp.headers().get(header::LOCATION).unwrap(),
        "https://id.example.com/oauth/authorize"
    );
    assert!(resp.headers().get(header::SET_COOKIE).is_some());

    // Invalid header value (CRLF) must return Err instead of panicking.
    assert!(redirect_found("/bad\r\nheader", HeaderMap::new()).is_err());
}

#[tokio::test]
async fn login_rejects_mismatched_iss_with_400_bad_request() {
    let issuer = spawn_unavailable_oidc_stub().await;
    let base = spawn_auth_test_server(issuer.clone()).await;
    let client = no_redirect_client();

    for bad_iss in [
        "https://evil.example".to_string(),
        format!("{issuer}/"),
        String::new(),
    ] {
        let url =
            Url::parse_with_params(&format!("{base}/auth/login"), &[("iss", bad_iss.as_str())])
                .unwrap();
        let resp = client.get(url).send().await.unwrap();
        assert_eq!(resp.status(), StatusCode::BAD_REQUEST, "iss={bad_iss:?}");
        let body: Value = resp.json().await.unwrap();
        assert_eq!(body["code"], "invalid_issuer");
    }

    let post_resp = client
        .post(format!("{base}/auth/login"))
        .form(&[("iss", "https://evil.example")])
        .send()
        .await
        .unwrap();
    assert_eq!(post_resp.status(), StatusCode::BAD_REQUEST);
    let post_body: Value = post_resp.json().await.unwrap();
    assert_eq!(post_body["code"], "invalid_issuer");
}

#[tokio::test]
async fn login_accepts_exact_iss_and_missing_iss_on_get_and_post_with_302() {
    let issuer = spawn_unavailable_oidc_stub().await;
    let base = spawn_auth_test_server(issuer.clone()).await;
    let client = no_redirect_client();

    // GET with exact matching iss
    let url_with_iss =
        Url::parse_with_params(&format!("{base}/auth/login"), &[("iss", issuer.as_str())]).unwrap();
    let get_with_iss = client.get(url_with_iss).send().await.unwrap();
    assert_eq!(get_with_iss.status(), StatusCode::FOUND);
    assert_eq!(
        get_with_iss.headers().get(header::LOCATION).unwrap(),
        "/?auth_error=oidc_unavailable"
    );

    // POST (OIDC Core 1.0 §4) with exact matching iss
    let post_with_iss = client
        .post(format!("{base}/auth/login"))
        .form(&[("iss", issuer.as_str())])
        .send()
        .await
        .unwrap();
    assert_eq!(post_with_iss.status(), StatusCode::FOUND);
    assert_eq!(
        post_with_iss.headers().get(header::LOCATION).unwrap(),
        "/?auth_error=oidc_unavailable"
    );

    // SP-initiated GET without iss
    let get_without_iss = client
        .get(format!("{base}/auth/login"))
        .send()
        .await
        .unwrap();
    assert_eq!(get_without_iss.status(), StatusCode::FOUND);
    assert_eq!(
        get_without_iss.headers().get(header::LOCATION).unwrap(),
        "/?auth_error=oidc_unavailable"
    );
}

#[tokio::test]
async fn unverified_callback_access_denied_redirects_302_without_clearing_session() {
    let issuer = spawn_unavailable_oidc_stub().await;
    let base = spawn_auth_test_server(issuer).await;
    let client = no_redirect_client();

    let resp = client
        .get(format!("{base}/auth/callback?error=access_denied"))
        .header(header::COOKIE, "ridge_session=existing-session-token")
        .send()
        .await
        .unwrap();

    assert_eq!(resp.status(), StatusCode::FOUND);
    assert_eq!(
        resp.headers().get(header::LOCATION).unwrap(),
        "/?auth_error=access_denied"
    );

    let set_cookies: Vec<&str> = resp
        .headers()
        .get_all(header::SET_COOKIE)
        .iter()
        .filter_map(|v| v.to_str().ok())
        .collect();
    assert!(
        set_cookies.iter().any(|c| c.starts_with("ridge_oidc_tx=;")),
        "expected oidc_tx cookie to be cleared: {set_cookies:?}"
    );
    assert!(
        !set_cookies.iter().any(|c| c.starts_with("ridge_session=")),
        "unverified callback error must not clear an existing session cookie: {set_cookies:?}"
    );
}

#[tokio::test]
async fn mobile_login_validates_redirect_uri_and_pkce_and_redirects_on_unavailable_oidc() {
    let issuer = spawn_unavailable_oidc_stub().await;
    let base = spawn_auth_test_server(issuer).await;
    let client = no_redirect_client();
    let valid_challenge = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM";

    let bad_uri = Url::parse_with_params(
        &format!("{base}/auth/mobile/login"),
        &[
            ("code_challenge", valid_challenge),
            ("redirect_uri", "evil://callback"),
        ],
    )
    .unwrap();
    let resp = client.get(bad_uri).send().await.unwrap();
    assert_eq!(resp.status(), StatusCode::BAD_REQUEST);
    let body: Value = resp.json().await.unwrap();
    assert_eq!(body["code"], "invalid_redirect_uri");

    let bad_pkce = Url::parse_with_params(
        &format!("{base}/auth/mobile/login"),
        &[
            ("code_challenge", "too-short"),
            ("redirect_uri", DEFAULT_MOBILE_REDIRECT_URI),
        ],
    )
    .unwrap();
    let resp = client.get(bad_pkce).send().await.unwrap();
    assert_eq!(resp.status(), StatusCode::BAD_REQUEST);
    let body: Value = resp.json().await.unwrap();
    assert_eq!(body["code"], "invalid_pkce");

    let ok_url = Url::parse_with_params(
        &format!("{base}/auth/mobile/login"),
        &[
            ("code_challenge", valid_challenge),
            ("redirect_uri", DEFAULT_MOBILE_REDIRECT_URI),
        ],
    )
    .unwrap();
    let resp = client.get(ok_url).send().await.unwrap();
    assert_eq!(resp.status(), StatusCode::FOUND);
    assert_eq!(
        resp.headers().get(header::LOCATION).unwrap(),
        "ridge://auth/callback?error=oidc_unavailable"
    );
}
