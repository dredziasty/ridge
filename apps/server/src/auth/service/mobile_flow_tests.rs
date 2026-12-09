use super::*;
use crate::auth::config::DEFAULT_MOBILE_REDIRECT_URI;
use sqlx::postgres::PgPoolOptions;

fn sample_auth_config() -> AuthConfig {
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
        oidc_allowed_groups: Default::default(),
        oidc_ca_cert_path: None,
        cookie_secure: true,
        trust_proxy: false,
        session_ttl_days: 30,
        session_max_age_days: 90,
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

#[test]
fn verify_pkce_s256_accepts_match_and_rejects_mismatch_or_malformed() {
    let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    let challenge = pkce_challenge(verifier);

    assert!(verify_pkce_s256(verifier, &challenge).is_ok());

    let wrong = "xBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    assert!(matches!(
        verify_pkce_s256(wrong, &challenge),
        Err(AuthError::Unauthorized(_))
    ));
    assert!(matches!(
        verify_pkce_s256("too-short", &challenge),
        Err(AuthError::Unauthorized(_))
    ));
}

#[test]
fn validate_mobile_login_params_rejects_disallowed_redirect_and_bad_pkce() {
    let cfg = sample_auth_config();
    let challenge = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM";

    assert!(validate_mobile_login_params(&cfg, DEFAULT_MOBILE_REDIRECT_URI, challenge, None).is_ok());
    assert!(
        validate_mobile_login_params(
            &cfg,
            DEFAULT_MOBILE_REDIRECT_URI,
            challenge,
            Some("https://id.example.com")
        )
        .is_ok()
    );

    assert!(matches!(
        validate_mobile_login_params(&cfg, "evil://auth/callback", challenge, None),
        Err(AuthError::InvalidRedirectUri)
    ));
    assert!(matches!(
        validate_mobile_login_params(&cfg, "ridge://auth/*", challenge, None),
        Err(AuthError::InvalidRedirectUri)
    ));
    assert!(matches!(
        validate_mobile_login_params(&cfg, DEFAULT_MOBILE_REDIRECT_URI, "bad-challenge", None),
        Err(AuthError::InvalidPkce(_))
    ));
    assert!(matches!(
        validate_mobile_login_params(
            &cfg,
            DEFAULT_MOBILE_REDIRECT_URI,
            challenge,
            Some("https://evil.example.com")
        ),
        Err(AuthError::InvalidIssuer)
    ));
}

#[test]
fn format_mobile_user_agent_sanitizes_control_chars_and_uses_fallback() {
    assert_eq!(
        format_mobile_user_agent(Some("  Pixel\r\n 9 Pro  "), "Dart/3.5"),
        "Ridge Mobile (Pixel 9 Pro)"
    );
    assert_eq!(format_mobile_user_agent(None, "Ridge-Android/1.0"), "Ridge-Android/1.0");
    assert_eq!(format_mobile_user_agent(Some("   "), "   "), "Ridge Mobile");
}

#[tokio::test]
async fn db_mobile_code_exchange_enforces_pkce_single_use_and_expiry() {
    let Some(db) = try_connect_test_db().await else {
        return;
    };
    let cfg = sample_auth_config();
    let suffix = Uuid::now_v7();
    let user = repo::upsert_oidc_user(
        &db,
        "https://test-mobile-flow.local",
        &format!("sub-{suffix}"),
        &format!("mobile_test_{suffix}"),
        "Mobile Tester",
        "user",
    )
    .await
    .expect("create synthetic test user");

    let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    let challenge = pkce_challenge(verifier);

    // 1. Valid exchange creates Bearer session and returns user profile
    let code = issue_mobile_auth_code(&db, user.id, &challenge)
        .await
        .expect("issue code");
    let session = exchange_mobile_code(
        &db,
        &cfg,
        MobileExchangeParams {
            code: &code,
            code_verifier: verifier,
            device_name: Some("Pixel 9 Pro"),
            fallback_user_agent: "Dart",
        },
    )
    .await
    .expect("valid PKCE exchange succeeds");
    assert_eq!(session.profile.user.id, user.id);
    assert!(!session.session_token.is_empty());

    // 2. Single-use code replay is rejected
    let replay = exchange_mobile_code(
        &db,
        &cfg,
        MobileExchangeParams {
            code: &code,
            code_verifier: verifier,
            device_name: Some("Pixel 9 Pro"),
            fallback_user_agent: "Dart",
        },
    )
    .await;
    assert!(matches!(replay, Err(AuthError::Unauthorized(_))));

    // 3. PKCE mismatch rejects AND consumes the code so retry fails
    let code2 = issue_mobile_auth_code(&db, user.id, &challenge)
        .await
        .expect("issue second code");
    let wrong_verifier = "xBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    let mismatch = exchange_mobile_code(
        &db,
        &cfg,
        MobileExchangeParams {
            code: &code2,
            code_verifier: wrong_verifier,
            device_name: None,
            fallback_user_agent: "Dart",
        },
    )
    .await;
    assert!(matches!(mismatch, Err(AuthError::Unauthorized(_))));

    let retry_after_mismatch = exchange_mobile_code(
        &db,
        &cfg,
        MobileExchangeParams {
            code: &code2,
            code_verifier: verifier,
            device_name: None,
            fallback_user_agent: "Dart",
        },
    )
    .await;
    assert!(matches!(
        retry_after_mismatch,
        Err(AuthError::Unauthorized(_))
    ));

    // 4. Expired code is rejected and cleaned up by cleanup_expired
    let (expired_code, expired_hash) = generate_random_token().unwrap();
    repo::insert_mobile_auth_code(
        &db,
        &expired_hash,
        user.id,
        &challenge,
        Utc::now() - Duration::seconds(5),
    )
    .await
    .expect("insert expired code");

    let expired_res = exchange_mobile_code(
        &db,
        &cfg,
        MobileExchangeParams {
            code: &expired_code,
            code_verifier: verifier,
            device_name: None,
            fallback_user_agent: "Dart",
        },
    )
    .await;
    assert!(matches!(expired_res, Err(AuthError::Unauthorized(_))));

    let counts = repo::cleanup_expired(&db).await.expect("cleanup expired");
    assert!(counts.mobile_codes >= 1);

    let _ = repo::delete_user_by_id(&db, user.id).await;
}
