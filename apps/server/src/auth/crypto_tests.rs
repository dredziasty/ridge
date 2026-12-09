use super::*;

#[test]
fn computes_rfc7636_pkce_s256_challenge() {
    // RFC 7636 Appendix B test vector
    let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    let challenge = pkce_challenge(verifier);
    assert_eq!(challenge, "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM");
    assert!(is_valid_pkce_verifier(verifier));
    assert!(is_valid_pkce_challenge(&challenge));
}

#[test]
fn validates_pkce_formats_and_constant_time_eq() {
    assert!(constant_time_eq(b"abc123", b"abc123"));
    assert!(!constant_time_eq(b"abc123", b"abc124"));
    assert!(!constant_time_eq(b"abc", b"abcd"));

    assert!(!is_valid_pkce_challenge("too-short"));
    assert!(!is_valid_pkce_challenge(
        "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-c="
    ));
    assert!(!is_valid_pkce_challenge(
        "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cMextra"
    ));

    assert!(!is_valid_pkce_verifier("short"));
    assert!(!is_valid_pkce_verifier(&"a".repeat(129)));
    assert!(is_valid_pkce_verifier(&"a".repeat(128)));
    assert!(!is_valid_pkce_verifier(&format!("{} space", "a".repeat(40))));
}
