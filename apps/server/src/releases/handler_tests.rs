use super::{RELEASE_TOKEN_HEADER, ReleasePublisher, require_admin_or_release_token};
use crate::{
    auth::{
        AuthState, OidcClient,
        config::{AuthConfig, DEFAULT_MOBILE_REDIRECT_URI},
    },
    releases::config::ReleaseConfig,
};
use axum::{
    Extension, Router,
    body::Body,
    http::{Method, Request, StatusCode},
    middleware,
    routing::get,
};
use sqlx::postgres::PgPoolOptions;
use std::sync::Arc;
use tower::ServiceExt;

fn dummy_auth_state() -> AuthState {
    let config = AuthConfig {
        oidc_issuer_url: "http://127.0.0.1:1".into(),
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
        .expect("lazy pool");
    let oidc = Arc::new(OidcClient::new(config.clone()));
    AuthState {
        db,
        config,
        oidc,
        on_admin_login: None,
        on_lifecycle: None,
    }
}

fn build_token_test_router(upload_token: Option<&str>) -> Router {
    let auth_state = dummy_auth_state();
    let cfg = Arc::new(ReleaseConfig {
        upload_token: upload_token.map(str::to_string),
        ..ReleaseConfig::default()
    });
    Router::new()
        .route(
            "/admin/mobile/releases",
            get(|| async { StatusCode::OK }).post(
                |Extension(pub_kind): Extension<ReleasePublisher>| async move {
                    match pub_kind {
                        ReleasePublisher::Token => StatusCode::CREATED,
                        ReleasePublisher::Admin(_) => StatusCode::OK,
                    }
                },
            ),
        )
        .layer(middleware::from_fn_with_state(
            auth_state,
            require_admin_or_release_token,
        ))
        .layer(Extension(cfg))
}

#[tokio::test]
async fn upload_token_allows_only_post_and_validates_secret() {
    let token = "0123456789abcdef0123456789abcdef";
    let app = build_token_test_router(Some(token));

    // Valid token on POST succeeds
    let ok_post = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/admin/mobile/releases")
                .header(RELEASE_TOKEN_HEADER, token)
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(ok_post.status(), StatusCode::CREATED);

    // Wrong token on POST -> 401
    let bad_post = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/admin/mobile/releases")
                .header(RELEASE_TOKEN_HEADER, "wrong-token-value-12345678901234")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(bad_post.status(), StatusCode::UNAUTHORIZED);

    // Valid token on GET -> 403 (POST-only scope)
    let bad_get = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::GET)
                .uri("/admin/mobile/releases")
                .header(RELEASE_TOKEN_HEADER, token)
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(bad_get.status(), StatusCode::FORBIDDEN);

    // Missing token and missing session -> 401
    let no_auth = app
        .oneshot(
            Request::builder()
                .method(Method::GET)
                .uri("/admin/mobile/releases")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(no_auth.status(), StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn upload_token_is_rejected_when_disabled() {
    let app = build_token_test_router(None);
    let resp = app
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/admin/mobile/releases")
                .header(RELEASE_TOKEN_HEADER, "0123456789abcdef0123456789abcdef")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::UNAUTHORIZED);
}
