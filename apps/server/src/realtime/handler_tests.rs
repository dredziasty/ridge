use super::super::{RealtimeHub, SessionRevokedReason, router};
use crate::auth::{
    AuthConfig, AuthState, OidcClient, config::DEFAULT_MOBILE_REDIRECT_URI, require_auth, service,
};
use axum::{
    Router,
    extract::FromRef,
    http::{StatusCode, header},
    middleware,
};
use sqlx::{PgPool, postgres::PgPoolOptions};
use std::sync::Arc;
use tokio::{
    io::{AsyncReadExt, AsyncWriteExt},
    net::{TcpListener, TcpStream},
    time::timeout,
};

#[derive(Clone)]
struct WsTestState {
    auth: AuthState,
    realtime: Arc<RealtimeHub>,
}

impl FromRef<WsTestState> for AuthState {
    fn from_ref(s: &WsTestState) -> Self {
        s.auth.clone()
    }
}

impl FromRef<WsTestState> for Arc<RealtimeHub> {
    fn from_ref(s: &WsTestState) -> Self {
        Arc::clone(&s.realtime)
    }
}

async fn try_connect_test_db() -> Option<PgPool> {
    let _ = dotenvy::from_filename("../../.env").or_else(|_| dotenvy::dotenv());
    let url = std::env::var("DATABASE_URL").ok()?;
    PgPoolOptions::new()
        .max_connections(2)
        .connect(&url)
        .await
        .ok()
}

fn ws_test_auth_config() -> AuthConfig {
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

#[tokio::test]
async fn ws_authenticates_bearer_token_and_delivers_session_revoked_frame() {
    let Some(db) = try_connect_test_db().await else {
        return;
    };

    let config = ws_test_auth_config();
    let oidc = Arc::new(OidcClient::new(config.clone()));
    let hub = Arc::new(RealtimeHub::new());
    let auth_state = AuthState {
        db: db.clone(),
        config,
        oidc,
        on_admin_login: None,
        on_lifecycle: None,
    };
    let state = WsTestState {
        auth: auth_state.clone(),
        realtime: Arc::clone(&hub),
    };

    let app = Router::new()
        .merge(router())
        .layer(middleware::from_fn_with_state(auth_state, require_auth))
        .with_state(state);

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });

    let (user_id, bearer_token) =
        service::create_test_bearer_session(&db, "https://test-ws.local", "ws_test")
            .await
            .expect("create synthetic bearer session");

    // 1. Invalid Bearer token is rejected with 401
    let client = reqwest::Client::new();
    let ws_bad = client
        .get(format!("http://{addr}/ws"))
        .bearer_auth("invalid-token")
        .header(header::UPGRADE, "websocket")
        .header(header::CONNECTION, "Upgrade")
        .header("sec-websocket-key", "dGhlIHNhbXBsZSBub25jZQ==")
        .header("sec-websocket-version", "13")
        .send()
        .await
        .unwrap();
    assert_eq!(ws_bad.status(), StatusCode::UNAUTHORIZED);

    // 2. Valid Bearer token upgrades cleanly (HTTP 101) without browser Origin/Sec-Fetch-Site headers
    let mut stream = TcpStream::connect(addr).await.unwrap();
    let req = format!(
        "GET /ws?client_id=mobile-ws-test HTTP/1.1\r\n\
         Host: {addr}\r\n\
         Upgrade: websocket\r\n\
         Connection: Upgrade\r\n\
         Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n\
         Sec-WebSocket-Version: 13\r\n\
         Authorization: Bearer {bearer_token}\r\n\r\n"
    );
    stream.write_all(req.as_bytes()).await.unwrap();

    let mut buf = vec![0u8; 1024];
    let n = timeout(std::time::Duration::from_secs(3), stream.read(&mut buf))
        .await
        .unwrap()
        .unwrap();
    let handshake = String::from_utf8_lossy(&buf[..n]);
    assert!(
        handshake.starts_with("HTTP/1.1 101"),
        "expected 101 Switching Protocols, got: {handshake}"
    );

    // 3. Session revocation reaches Bearer WebSocket immediately
    tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    hub.revoke_user_sessions(user_id, SessionRevokedReason::Revoked);

    let mut frame_buf = vec![0u8; 512];
    let fn_len = timeout(std::time::Duration::from_secs(3), stream.read(&mut frame_buf))
        .await
        .unwrap()
        .unwrap();
    let frame_str = String::from_utf8_lossy(&frame_buf[..fn_len]);
    assert!(
        frame_str.contains("session_revoked"),
        "expected session_revoked WS frame, got: {frame_str:?}"
    );

    let _ = service::delete_test_user(&db, user_id).await;
}
