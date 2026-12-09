use super::*;
use crate::auth::{
    OidcClient,
    config::{AuthConfig, DEFAULT_MOBILE_REDIRECT_URI},
    crypto::generate_random_token,
    public_router, repo,
};
use axum::{
    Json, Router,
    http::{StatusCode, header},
    middleware,
    routing::post,
};
use chrono::{Duration, Utc};
use serde_json::{Value, json};
use sqlx::{PgPool, postgres::PgPoolOptions};
use std::sync::Arc;
use tokio::net::TcpListener;
use uuid::Uuid;

async fn try_connect_test_db() -> Option<PgPool> {
    let _ = dotenvy::from_filename("../../.env").or_else(|_| dotenvy::dotenv());
    let url = std::env::var("DATABASE_URL").ok()?;
    PgPoolOptions::new()
        .max_connections(2)
        .connect(&url)
        .await
        .ok()
}

fn test_auth_config() -> AuthConfig {
    AuthConfig {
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
    }
}

async fn spawn_protected_server(db: PgPool) -> String {
    let config = test_auth_config();
    let oidc = Arc::new(OidcClient::new(config.clone()));
    let auth_state = AuthState {
        db,
        config,
        oidc,
        on_admin_login: None,
        on_lifecycle: None,
    };

    let protected = Router::new()
        .route(
            "/protected/mutate",
            post(|user: AuthUser| async move { Json(json!({ "user_id": user.id.to_string() })) }),
        )
        .layer(middleware::from_fn_with_state(
            auth_state.clone(),
            require_auth,
        ));

    let app = Router::new()
        .merge(public_router())
        .merge(protected)
        .with_state(auth_state);

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    format!("http://{addr}")
}

#[tokio::test]
async fn bearer_auth_bypasses_csrf_handles_status_logout_and_rejects_invalid_tokens() {
    let Some(db) = try_connect_test_db().await else {
        return;
    };
    let base = spawn_protected_server(db.clone()).await;
    let client = reqwest::Client::new();

    let suffix = Uuid::now_v7();
    let user = repo::upsert_oidc_user(
        &db,
        "https://test-middleware.local",
        &format!("sub-{suffix}"),
        &format!("mw_test_{suffix}"),
        "Middleware Tester",
        "user",
    )
    .await
    .expect("create synthetic user");

    let (bearer_token, bearer_hash) = generate_random_token().unwrap();
    let (cookie_token, cookie_hash) = generate_random_token().unwrap();
    let expires = Utc::now() + Duration::hours(1);
    repo::create_session(&db, user.id, &bearer_hash, "Ridge Mobile (Test)", expires)
        .await
        .expect("create bearer session");
    repo::create_session(&db, user.id, &cookie_hash, "Web Browser", expires)
        .await
        .expect("create cookie session");

    // 1. Bearer POST succeeds without browser CSRF headers
    let resp = client
        .post(format!("{base}/protected/mutate"))
        .bearer_auth(&bearer_token)
        .send()
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::OK);
    let body: Value = resp.json().await.unwrap();
    assert_eq!(body["user_id"], user.id.to_string());

    // 2. Cookie POST without CSRF headers is still rejected with 403 Forbidden
    let cookie_no_csrf = client
        .post(format!("{base}/protected/mutate"))
        .header(header::COOKIE, format!("ridge_session={cookie_token}"))
        .send()
        .await
        .unwrap();
    assert_eq!(cookie_no_csrf.status(), StatusCode::FORBIDDEN);

    // 3. Cookie POST with CSRF header succeeds
    let cookie_with_csrf = client
        .post(format!("{base}/protected/mutate"))
        .header(header::COOKIE, format!("ridge_session={cookie_token}"))
        .header("x-requested-with", "ridge")
        .send()
        .await
        .unwrap();
    assert_eq!(cookie_with_csrf.status(), StatusCode::OK);

    // 4. Invalid Bearer is rejected with 401 (does not fall back to cookie)
    let invalid_bearer = client
        .post(format!("{base}/protected/mutate"))
        .bearer_auth("invalid-token-value")
        .header(header::COOKIE, format!("ridge_session={cookie_token}"))
        .header("x-requested-with", "ridge")
        .send()
        .await
        .unwrap();
    assert_eq!(invalid_bearer.status(), StatusCode::UNAUTHORIZED);

    // 5. GET /auth/status authenticates via Bearer
    let status_resp = client
        .get(format!("{base}/auth/status"))
        .bearer_auth(&bearer_token)
        .send()
        .await
        .unwrap();
    assert_eq!(status_resp.status(), StatusCode::OK);
    let status_json: Value = status_resp.json().await.unwrap();
    assert_eq!(status_json["authenticated"], true);
    assert_eq!(status_json["user"]["id"], user.id.to_string());

    // 6. POST /auth/logout with Bearer succeeds without CSRF headers and revokes token
    let logout_resp = client
        .post(format!("{base}/auth/logout"))
        .bearer_auth(&bearer_token)
        .send()
        .await
        .unwrap();
    assert_eq!(logout_resp.status(), StatusCode::OK);
    let logout_json: Value = logout_resp.json().await.unwrap();
    assert_eq!(logout_json["ok"], true);

    let after_logout = client
        .post(format!("{base}/protected/mutate"))
        .bearer_auth(&bearer_token)
        .send()
        .await
        .unwrap();
    assert_eq!(after_logout.status(), StatusCode::UNAUTHORIZED);

    let _ = repo::delete_user_by_id(&db, user.id).await;
}
