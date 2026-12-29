use super::{
    config::{
        DEMO_SESSION_COOKIE_NAME, DEMO_TERRAIN_MAX_BODY_BYTES, DemoConfig, derive_secret_key,
    },
    error::DemoError,
    rate_limit::{DemoRateLimiter, extract_client_ip, normalize_rate_limit_ip},
    router,
    service::DemoService,
    turnstile::{
        DemoSessionClaims, hmac_sha256, issue_session_token, sign_session_claims,
        verify_session_token,
    },
};
use crate::{
    auth::{
        AuthState, OidcClient,
        config::{AuthConfig, DEFAULT_MOBILE_REDIRECT_URI},
    },
    dem::{DemConfig, DemService, DemSourceMode},
    jobs::JobQueue,
    realtime::RealtimeHub,
    routes::ExportConcurrencyLimiter,
    state::AppState,
    storage::{LocalPhotoStorage, LocalReleaseStorage, PhotoStorage, ReleaseStorage},
};
use axum::{
    Form, Json, Router,
    body::Body,
    http::{Method, Request, StatusCode, header},
    routing::{get, post},
};
use chrono::Utc;
use ridge_cache::{CacheConfig, TieredTileCache};
use ridge_core::{
    RidgeCore,
    routing::{RoutingEngine, TrailGraph, haversine_m},
};
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::postgres::PgPoolOptions;
use std::{
    net::{IpAddr, Ipv4Addr, Ipv6Addr},
    sync::{
        Arc,
        atomic::{AtomicUsize, Ordering},
    },
    time::{Duration, Instant},
};
use tokio::net::TcpListener;
use tower::ServiceExt;

#[derive(Deserialize)]
struct StubTurnstileForm {
    secret: String,
    response: String,
}

async fn spawn_turnstile_stub(expected_secret: &'static str) -> String {
    let app = Router::new().route(
        "/siteverify",
        post(move |Form(form): Form<StubTurnstileForm>| async move {
            if form.secret != expected_secret {
                return Json(json!({ "success": false, "error-codes": ["invalid-input-secret"] }));
            }
            match form.response.as_str() {
                "valid-token" => Json(json!({
                    "success": true,
                    "hostname": "demo.ridge.example"
                })),
                "wrong-host-token" => Json(json!({
                    "success": true,
                    "hostname": "evil.example"
                })),
                _ => Json(json!({
                    "success": false,
                    "error-codes": ["invalid-input-response"]
                })),
            }
        }),
    );

    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    format!("http://{addr}/siteverify")
}

async fn spawn_unavailable_stub() -> String {
    let app = Router::new().route(
        "/siteverify",
        post(|| async { StatusCode::SERVICE_UNAVAILABLE }),
    );
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    format!("http://{addr}/siteverify")
}

fn build_tatra_test_graph() -> TrailGraph {
    let coords = vec![
        [20.000_f32, 49.250_f32],
        [20.005_f32, 49.252_f32],
        [20.010_f32, 49.250_f32],
    ];
    let w01 = haversine_m(coords[0], coords[1]);
    let w12 = haversine_m(coords[1], coords[2]);
    TrailGraph {
        coords,
        offsets: vec![0, 1, 3, 4],
        targets: vec![1, 0, 2, 1],
        weights: vec![w01, w01, w12, w12],
    }
}

fn build_test_app_state(gugik_nmt_url: Option<String>) -> (AppState, std::path::PathBuf) {
    let auth_config = AuthConfig {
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
    let oidc = Arc::new(OidcClient::new(auth_config.clone()));
    let auth_state = AuthState {
        db: db.clone(),
        config: auth_config,
        oidc,
        on_admin_login: None,
        on_lifecycle: None,
    };

    let core = Arc::new(RidgeCore::from_routing_engine(RoutingEngine::from_graph(
        build_tatra_test_graph(),
    )));
    let cache_path = std::env::temp_dir().join(format!(
        "ridge-demo-http-test-{}.redb",
        uuid::Uuid::now_v7()
    ));
    let tile_cache = Arc::new(
        TieredTileCache::open(&cache_path, CacheConfig::server_default()).expect("open cache"),
    );
    let mut dem_config = DemConfig {
        default_source: DemSourceMode::Auto,
        ..DemConfig::default()
    };
    if let Some(url) = gugik_nmt_url {
        dem_config.gugik_nmt_url = url;
    }
    let dem = Arc::new(DemService::new(
        Arc::clone(&core),
        Arc::clone(&tile_cache),
        dem_config,
    ));
    let photo_storage: Arc<dyn PhotoStorage> =
        Arc::new(LocalPhotoStorage::new(std::env::temp_dir()));
    let release_storage: Arc<dyn ReleaseStorage> =
        Arc::new(LocalReleaseStorage::new(std::env::temp_dir()));
    let job_queue = Arc::new(JobQueue::new(db.clone()));
    let realtime = Arc::new(RealtimeHub::new());

    (
        AppState {
            core,
            db,
            tile_cache,
            dem,
            auth_state,
            photo_storage,
            release_storage,
            job_queue,
            realtime,
        },
        cache_path,
    )
}

fn test_demo_config(verify_url: String) -> DemoConfig {
    DemoConfig {
        enabled: true,
        turnstile_site_key: Some("site-key-public".into()),
        turnstile_secret_key: Some("super-secret-turnstile-key".into()),
        turnstile_verify_url: verify_url,
        turnstile_expected_hostname: None,
        session_secret: derive_secret_key(b"test-demo-session-hmac-secret-0123456789"),
        session_ttl_secs: 3600,
        cookie_secure: false,
        trust_proxy: true,
        max_routing_distance_km: 35.0,
        max_terrain_span_km: 40.0,
        max_terrain_points: 2000,
        max_terrain_grid: 220,
        max_concurrent: 2,
        session_rpm_per_ip: 10,
        routing_rpm_per_ip: 30,
        routing_rpm_per_session: 20,
        terrain_rpm_per_ip: 10,
        terrain_rpm_per_session: 6,
    }
}

async fn response_json(resp: axum::response::Response) -> Value {
    let bytes = axum::body::to_bytes(resp.into_body(), 1024 * 1024)
        .await
        .unwrap();
    serde_json::from_slice(&bytes).unwrap()
}

fn hex_encode(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

#[test]
fn hmac_sha256_matches_rfc4231_test_vectors() {
    // RFC 4231 Test Case 1
    let key1 = [0x0bu8; 20];
    let mac1 = hmac_sha256(&key1, b"Hi There");
    assert_eq!(
        hex_encode(&mac1),
        "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    );

    // RFC 4231 Test Case 2
    let mac2 = hmac_sha256(b"Jefe", b"what do ya want for nothing?");
    assert_eq!(
        hex_encode(&mac2),
        "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    );

    // RFC 4231 Test Case 6 (key length 131 > SHA-256 block size 64)
    let key6 = [0xaau8; 131];
    let mac6 = hmac_sha256(&key6, b"Test Using Larger Than Block-Size Key - Hash Key First");
    assert_eq!(
        hex_encode(&mac6),
        "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
    );
}

#[test]
fn demo_session_cookie_signing_verification_expiry_and_tampering() {
    let secret = derive_secret_key(b"unit-test-secret-0123456789abcdef");
    let wrong_secret = derive_secret_key(b"different-secret-0123456789abcdef");
    let now = 1_700_000_000_i64;

    let issued = issue_session_token(&secret, now, 1800).unwrap();
    let verified = verify_session_token(&issued.cookie_value, &secret, now + 100).unwrap();
    assert_eq!(verified, issued.claims);

    // Expired token is rejected
    let expired = verify_session_token(&issued.cookie_value, &secret, now + 1800);
    assert!(matches!(expired, Err(DemoError::SessionExpired)));

    // Wrong signing secret is rejected
    let bad_secret = verify_session_token(&issued.cookie_value, &wrong_secret, now + 10);
    assert!(matches!(bad_secret, Err(DemoError::SessionInvalid)));

    // Tampered payload (extended expiry) is rejected
    let tampered_payload = format!(
        "v1.{}.{}.{}.{}",
        issued.claims.session_id,
        issued.claims.issued_at,
        issued.claims.expires_at + 9999,
        issued.cookie_value.rsplit_once('.').unwrap().1
    );
    assert!(matches!(
        verify_session_token(&tampered_payload, &secret, now + 10),
        Err(DemoError::SessionInvalid)
    ));

    // Tampered signature byte is rejected
    let mut chars: Vec<char> = issued.cookie_value.chars().collect();
    let last = chars.last_mut().unwrap();
    *last = if *last == 'A' { 'B' } else { 'A' };
    let tampered_sig: String = chars.into_iter().collect();
    assert!(matches!(
        verify_session_token(&tampered_sig, &secret, now + 10),
        Err(DemoError::SessionInvalid)
    ));

    // Future-dated token beyond skew tolerance is rejected
    let future_claims = DemoSessionClaims {
        session_id: "future_sid".into(),
        issued_at: now + 300,
        expires_at: now + 3900,
    };
    let future_tok = sign_session_claims(&future_claims, &secret);
    assert!(matches!(
        verify_session_token(&future_tok, &secret, now),
        Err(DemoError::SessionInvalid)
    ));
}

#[test]
fn client_ip_extraction_respects_trust_proxy_and_normalizes_ipv6() {
    let peer = Some(IpAddr::V4(Ipv4Addr::new(10, 0, 0, 5)));

    // trust_proxy=false ignores proxy headers completely (anti-spoofing)
    let untrusted = extract_client_ip(
        Some("198.51.100.10"),
        Some("203.0.113.1, 203.0.113.2"),
        peer,
        false,
    );
    assert_eq!(untrusted, IpAddr::V4(Ipv4Addr::new(10, 0, 0, 5)));

    // trust_proxy=true prefers CF-Connecting-IP over X-Forwarded-For
    let cf = extract_client_ip(
        Some("198.51.100.10"),
        Some("203.0.113.1, 203.0.113.2"),
        peer,
        true,
    );
    assert_eq!(cf, IpAddr::V4(Ipv4Addr::new(198, 51, 100, 10)));

    // trust_proxy=true takes rightmost valid X-Forwarded-For (edge-appended)
    let xff = extract_client_ip(None, Some("1.2.3.4, 203.0.113.99"), peer, true);
    assert_eq!(xff, IpAddr::V4(Ipv4Addr::new(203, 0, 113, 99)));

    // IPv4-mapped IPv6 normalizes to IPv4
    let mapped: IpAddr = "::ffff:203.0.113.7".parse().unwrap();
    assert_eq!(
        normalize_rate_limit_ip(mapped),
        IpAddr::V4(Ipv4Addr::new(203, 0, 113, 7))
    );

    // Native IPv6 addresses in the same /64 collapse to the same bucket
    let v6_a: IpAddr = "2001:db8:abcd:1234::1".parse().unwrap();
    let v6_b: IpAddr = "2001:db8:abcd:1234:ffff:eeee:dddd:cccc".parse().unwrap();
    assert_eq!(normalize_rate_limit_ip(v6_a), normalize_rate_limit_ip(v6_b));
    assert_eq!(
        normalize_rate_limit_ip(v6_a),
        IpAddr::V6("2001:db8:abcd:1234::".parse::<Ipv6Addr>().unwrap())
    );
}

#[test]
fn token_bucket_enforces_per_ip_per_session_and_refill_and_separate_semaphore() {
    let mut cfg = test_demo_config("http://127.0.0.1:1".into());
    cfg.routing_rpm_per_ip = 3;
    cfg.routing_rpm_per_session = 2;
    cfg.max_concurrent = 1;

    let limiter = DemoRateLimiter::from_config(&cfg);
    let t0 = Instant::now();
    let ip1 = IpAddr::V4(Ipv4Addr::new(198, 51, 100, 1));
    let ip2 = IpAddr::V4(Ipv4Addr::new(198, 51, 100, 2));

    // Per-session limit (2) trips on 3rd request even when client IP rotates
    assert!(limiter.check_routing(ip1, "sess-a", t0).is_ok());
    assert!(limiter.check_routing(ip2, "sess-a", t0).is_ok());
    let err = limiter.check_routing(ip2, "sess-a", t0).unwrap_err();
    assert!(matches!(err, DemoError::RateLimited { retry_after_secs } if retry_after_secs >= 1));

    // After 31 seconds (refill = 2/60 = 1 token per 30s), session gets 1 token back
    assert!(
        limiter
            .check_routing(ip2, "sess-a", t0 + Duration::from_secs(31))
            .is_ok()
    );

    // Per-IP limit (3) trips across distinct sessions from same IP
    let ip3 = IpAddr::V4(Ipv4Addr::new(198, 51, 100, 3));
    assert!(limiter.check_routing(ip3, "s1", t0).is_ok());
    assert!(limiter.check_routing(ip3, "s2", t0).is_ok());
    assert!(limiter.check_routing(ip3, "s3", t0).is_ok());
    assert!(matches!(
        limiter.check_routing(ip3, "s4", t0),
        Err(DemoError::RateLimited { .. })
    ));

    // Demo concurrency semaphore is completely separate from ExportConcurrencyLimiter
    let auth_exporter = ExportConcurrencyLimiter::new(1, 1);
    let _demo_permit = limiter.try_acquire_concurrency().unwrap();
    assert!(matches!(
        limiter.try_acquire_concurrency(),
        Err(DemoError::ConcurrencyLimited { .. })
    ));
    // Authenticated export limiter still has full capacity while demo semaphore is saturated
    assert!(auth_exporter.try_acquire(uuid::Uuid::now_v7(), false).is_ok());
}

#[tokio::test]
async fn demo_config_and_turnstile_session_lifecycle() {
    let verify_url = spawn_turnstile_stub("super-secret-turnstile-key").await;
    let mut cfg = test_demo_config(verify_url);
    cfg.turnstile_expected_hostname = Some("demo.ridge.example".into());
    cfg.session_rpm_per_ip = 3;

    let (state, cache_path) = build_test_app_state(None);
    let demo = Arc::new(DemoService::new(cfg));
    let app = router(demo).with_state(state);

    // GET /demo/config returns public flags only (no secrets)
    let resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/config")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::OK);
    assert_eq!(resp.headers().get(header::CACHE_CONTROL).unwrap(), "no-store");
    let config_body = response_json(resp).await;
    assert_eq!(config_body["enabled"], true);
    assert_eq!(config_body["turnstile_site_key"], "site-key-public");
    assert_eq!(config_body["bounds"]["max_routing_distance_km"], 35.0);
    assert_eq!(config_body["bounds"]["max_terrain_span_km"], 40.0);
    assert_eq!(config_body["bounds"]["max_terrain_points"], 2000);
    assert_eq!(
        config_body["bounds"]["max_terrain_body_bytes"],
        DEMO_TERRAIN_MAX_BODY_BYTES
    );
    assert!(!config_body.to_string().contains("super-secret"));

    // Invalid empty token -> 400
    let empty_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .header("cf-connecting-ip", "198.51.100.10")
                .body(Body::from(r#"{"turnstile_token":"   "}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(empty_resp.status(), StatusCode::BAD_REQUEST);

    // Rejected Turnstile token -> 403 without Set-Cookie
    let fail_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .header("cf-connecting-ip", "198.51.100.10")
                .body(Body::from(r#"{"turnstile_token":"bad-token"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(fail_resp.status(), StatusCode::FORBIDDEN);
    assert!(fail_resp.headers().get(header::SET_COOKIE).is_none());

    // Hostname mismatch -> 403
    let host_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .header("cf-connecting-ip", "198.51.100.10")
                .body(Body::from(r#"{"turnstile_token":"wrong-host-token"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(host_resp.status(), StatusCode::FORBIDDEN);

    // 4th request from same IP exceeds session_rpm_per_ip=3 -> 429 + Retry-After
    let rl_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .header("cf-connecting-ip", "198.51.100.10")
                .body(Body::from(r#"{"turnstile_token":"valid-token"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(rl_resp.status(), StatusCode::TOO_MANY_REQUESTS);
    assert!(rl_resp.headers().get(header::RETRY_AFTER).is_some());

    // Valid token from fresh IP -> 200 OK + HttpOnly demo_session cookie
    let ok_resp = app
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .header("cf-connecting-ip", "198.51.100.20")
                .header("x-forwarded-proto", "https")
                .body(Body::from(r#"{"turnstile_token":"valid-token"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(ok_resp.status(), StatusCode::OK);
    assert_eq!(ok_resp.headers().get(header::CACHE_CONTROL).unwrap(), "no-store");
    let set_cookie = ok_resp
        .headers()
        .get(header::SET_COOKIE)
        .unwrap()
        .to_str()
        .unwrap();
    assert!(set_cookie.starts_with(&format!("{DEMO_SESSION_COOKIE_NAME}=v1.")));
    assert!(set_cookie.contains("HttpOnly"));
    assert!(set_cookie.contains("SameSite=Lax"));
    assert!(set_cookie.contains("Secure"));

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn turnstile_unavailable_returns_502() {
    let verify_url = spawn_unavailable_stub().await;
    let cfg = test_demo_config(verify_url);
    let (state, cache_path) = build_test_app_state(None);
    let app = router(Arc::new(DemoService::new(cfg))).with_state(state);

    let resp = app
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/session")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(r#"{"turnstile_token":"valid-token"}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::BAD_GATEWAY);
    let body = response_json(resp).await;
    assert_eq!(body["code"], "turnstile_unavailable");

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn demo_routing_enforces_cookie_haversine_distance_rate_limit_and_no_gugik() {
    let gugik_hits = Arc::new(AtomicUsize::new(0));
    let hits_clone = Arc::clone(&gugik_hits);
    let gugik_stub = Router::new().route(
        "/nmt",
        get(move || {
            let hits = Arc::clone(&hits_clone);
            async move {
                hits.fetch_add(1, Ordering::SeqCst);
                StatusCode::INTERNAL_SERVER_ERROR
            }
        }),
    );
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let gugik_addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, gugik_stub).await;
    });

    let mut cfg = test_demo_config("http://127.0.0.1:1".into());
    cfg.routing_rpm_per_session = 3;
    let issued = issue_session_token(&cfg.session_secret, Utc::now().timestamp(), 3600).unwrap();
    let cookie_header = format!("{DEMO_SESSION_COOKIE_NAME}={}", issued.cookie_value);

    let (state, cache_path) = build_test_app_state(Some(format!("http://{gugik_addr}/nmt")));
    let app = router(Arc::new(DemoService::new(cfg))).with_state(state);

    // 1. Missing cookie -> 401
    let no_cookie = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(no_cookie.status(), StatusCode::UNAUTHORIZED);

    // 2. Tampered cookie -> 401
    let bad_cookie = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .header(header::COOKIE, format!("{DEMO_SESSION_COOKIE_NAME}=v1.tampered.0.0.invalid"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(bad_cookie.status(), StatusCode::UNAUTHORIZED);

    // 3. Haversine straight-line distance > 35 km (~55 km) -> 400
    let too_far = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.0&lat2=49.75")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.30")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(too_far.status(), StatusCode::BAD_REQUEST);
    let far_body = response_json(too_far).await;
    assert_eq!(far_body["code"], "invalid_input");

    // 4. Valid short route (<= 35 km) -> 200 OK with RouteResponseDto & 0 GUGiK NMT calls
    let ok = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.30")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(ok.status(), StatusCode::OK);
    let route_body = response_json(ok).await;
    assert_eq!(route_body["coordinates"].as_array().unwrap().len(), 3);
    assert!(route_body["distance_km"].as_f64().unwrap() > 0.5);
    assert_eq!(
        gugik_hits.load(Ordering::SeqCst),
        0,
        "demo routing must never call live GUGiK NMT"
    );

    // 5. Consume remaining session token (3rd request) then 4th returns 429 + Retry-After
    let _third = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.30")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    let fourth = app
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.30")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(fourth.status(), StatusCode::TOO_MANY_REQUESTS);
    assert!(fourth.headers().get(header::RETRY_AFTER).is_some());

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn demo_terrain_enforces_cookie_body_limit_point_cap_span_cap_and_rate_limit() {
    let mut cfg = test_demo_config("http://127.0.0.1:1".into());
    cfg.terrain_rpm_per_session = 4;
    let issued = issue_session_token(&cfg.session_secret, Utc::now().timestamp(), 3600).unwrap();
    let cookie_header = format!("{DEMO_SESSION_COOKIE_NAME}={}", issued.cookie_value);

    let (state, cache_path) = build_test_app_state(None);
    let app = router(Arc::new(DemoService::new(cfg))).with_state(state);

    // 1. Missing session cookie -> 401
    let no_cookie = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(r#"{"coordinates":[[20.0,49.25],[20.01,49.26]]}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(no_cookie.status(), StatusCode::UNAUTHORIZED);

    // 2. Oversized HTTP body (> 256 KB) -> 413 Payload Too Large
    let oversized_body = " ".repeat(DEMO_TERRAIN_MAX_BODY_BYTES + 128);
    let too_large = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .body(Body::from(oversized_body))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(too_large.status(), StatusCode::PAYLOAD_TOO_LARGE);

    // 3. Polyline exceeding 2000 points (fits well under 256 KB) -> 400 Bad Request
    let many_points: Vec<[f32; 2]> = (0..2001)
        .map(|i| [20.0 + (i as f32) * 0.000_01, 49.25])
        .collect();
    let many_body = serde_json::to_vec(&json!({ "coordinates": many_points })).unwrap();
    assert!(many_body.len() < DEMO_TERRAIN_MAX_BODY_BYTES);
    let too_many_pts = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.40")
                .body(Body::from(many_body))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(too_many_pts.status(), StatusCode::BAD_REQUEST);

    // 4. Raw spatial span > 40 km (~55 km north-south) -> 400 Bad Request
    let wide_span = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.40")
                .body(Body::from(
                    r#"{"coordinates":[[20.0,49.0],[20.0,49.5]]}"#,
                ))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(wide_span.status(), StatusCode::BAD_REQUEST);

    // 5. Projected crop span > 40 km (25 km route + 100% margin = 75 km) -> 400 Bad Request
    let wide_crop = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.40")
                .body(Body::from(
                    r#"{"coordinates":[[20.0,49.0],[20.0,49.225]],"margin_pct":100.0}"#,
                ))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(wide_crop.status(), StatusCode::BAD_REQUEST);

    // 6. Polyline with < 2 points (4th request) -> 400 Bad Request
    let single_pt = app
        .clone()
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.40")
                .body(Body::from(r#"{"coordinates":[[20.0,49.25]]}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(single_pt.status(), StatusCode::BAD_REQUEST);

    // 7. 5th request exceeds terrain_rpm_per_session=4 -> 429 Too Many Requests + Retry-After
    let rl_resp = app
        .oneshot(
            Request::builder()
                .method(Method::POST)
                .uri("/demo/terrain")
                .header(header::CONTENT_TYPE, "application/json")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.40")
                .body(Body::from(r#"{"coordinates":[[20.0,49.25],[20.01,49.26]]}"#))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(rl_resp.status(), StatusCode::TOO_MANY_REQUESTS);
    assert!(rl_resp.headers().get(header::RETRY_AFTER).is_some());

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn demo_routing_returns_429_demo_busy_when_concurrency_semaphore_is_saturated() {
    let mut cfg = test_demo_config("http://127.0.0.1:1".into());
    cfg.max_concurrent = 1;
    let issued = issue_session_token(&cfg.session_secret, Utc::now().timestamp(), 3600).unwrap();
    let cookie_header = format!("{DEMO_SESSION_COOKIE_NAME}={}", issued.cookie_value);

    let (state, cache_path) = build_test_app_state(None);
    let demo = Arc::new(DemoService::new(cfg));
    let _held_permit = demo.rate_limiter().try_acquire_concurrency().unwrap();
    let app = router(demo).with_state(state);

    let resp = app
        .oneshot(
            Request::builder()
                .uri("/demo/routing?lon1=20.0&lat1=49.25&lon2=20.01&lat2=49.25")
                .header(header::COOKIE, &cookie_header)
                .header("cf-connecting-ip", "198.51.100.55")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(resp.status(), StatusCode::TOO_MANY_REQUESTS);
    assert!(resp.headers().get(header::RETRY_AFTER).is_some());
    let body = response_json(resp).await;
    assert_eq!(body["code"], "demo_busy");

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn demo_session_cannot_access_authenticated_tiles_or_telemetry_endpoints() {
    use crate::{
        auth::{require_admin, require_auth},
        telemetry::{self, TelemetryConfig, WebTelemetryService},
        tiles::{self, TrailTilesService},
    };
    use axum::middleware;

    let cfg = test_demo_config("http://127.0.0.1:1".into());
    let issued = issue_session_token(&cfg.session_secret, Utc::now().timestamp(), 3600).unwrap();
    let demo_cookie = format!("{DEMO_SESSION_COOKIE_NAME}={}", issued.cookie_value);

    let (state, cache_path) = build_test_app_state(None);
    let tile_cache = Arc::clone(&state.tile_cache);
    let auth_state = state.auth_state.clone();
    let trail_tiles = Arc::new(TrailTilesService::empty());
    let mut telemetry_env = std::collections::HashMap::new();
    telemetry_env.insert("RIDGE_WEB_TELEMETRY_ENABLED".to_string(), "true".to_string());
    let telemetry_cfg = TelemetryConfig::from_lookup(|k| telemetry_env.get(k).cloned());
    let web_telemetry = Arc::new(WebTelemetryService::from_config(&telemetry_cfg));

    let admin_routes = Router::new()
        .merge(tiles::admin_router())
        .layer(middleware::from_fn(require_admin));

    let authenticated_routes = Router::new()
        .merge(telemetry::authenticated_router(Arc::clone(&web_telemetry)))
        .merge(tiles::user_router(trail_tiles))
        .merge(admin_routes)
        .layer(middleware::from_fn_with_state(auth_state, require_auth));

    let app = Router::new()
        .merge(telemetry::public_router(web_telemetry))
        .merge(router(Arc::new(DemoService::new(cfg))))
        .merge(authenticated_routes)
        .with_state(state);

    // Public endpoints work without an auth session.
    let demo_cfg_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/demo/config")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(demo_cfg_resp.status(), StatusCode::OK);

    let tel_cfg_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/telemetry/config")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(tel_cfg_resp.status(), StatusCode::OK);

    // Every tiles and telemetry ingestion endpoint must reject anonymous AND demo-session callers.
    let protected_cases: &[(Method, &str, Option<&str>)] = &[
        (
            Method::GET,
            "/tiles?url=https%3A%2F%2Ftile.openstreetmap.org%2F12%2F2275%2F1400.png",
            None,
        ),
        (Method::GET, "/tiles/providers", None),
        (Method::GET, "/tiles/trails/12/2275/1400.pbf", None),
        (Method::GET, "/tiles/cache", None),
        (Method::DELETE, "/tiles/cache", None),
        (Method::POST, "/tiles/providers", Some("{}")),
        (Method::POST, "/telemetry/events", Some(r#"{"events":[]}"#)),
        (Method::POST, "/telemetry/v1/traces", Some("{}")),
    ];

    for (method, uri, body) in protected_cases {
        for cookie in [None, Some(demo_cookie.as_str())] {
            let mut builder = Request::builder()
                .method(method.clone())
                .uri(*uri)
                .header("origin", "http://localhost:5173")
                .header("x-requested-with", "ridge");
            if let Some(c) = cookie {
                builder = builder.header(header::COOKIE, c);
            }
            if body.is_some() {
                builder = builder.header(header::CONTENT_TYPE, "application/json");
            }
            let req = builder
                .body(Body::from(body.unwrap_or("")))
                .unwrap();
            let resp = app.clone().oneshot(req).await.unwrap();
            assert_eq!(
                resp.status(),
                StatusCode::UNAUTHORIZED,
                "expected 401 for {method} {uri} (demo_cookie={})",
                cookie.is_some()
            );
        }
    }

    assert_eq!(
        tile_cache.ram_snapshot().0,
        0,
        "anonymous/demo requests must never populate server tile_cache.redb"
    );

    let _ = std::fs::remove_file(&cache_path);
}
