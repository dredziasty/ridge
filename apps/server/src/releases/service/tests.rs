use super::{
    build_download_filename, normalize_expected_sha256, validate_changelog, validate_version_name,
};
use crate::releases::{dto::select_recommended_artifact, entity::MobileReleaseArtifact};
use chrono::Utc;
use uuid::Uuid;

fn sample_artifact(abi: &str) -> MobileReleaseArtifact {
    MobileReleaseArtifact {
        id: Uuid::now_v7(),
        release_id: Uuid::now_v7(),
        abi: abi.to_string(),
        file_name: format!("ridge-v1.0.0-{abi}.apk"),
        storage_key: format!("android/test/{abi}.apk"),
        size_bytes: 1024,
        sha256: "a".repeat(64),
        mime_type: "application/vnd.android.package-archive".to_string(),
        uploaded_at: Utc::now(),
    }
}

#[test]
fn validates_semver_version_names() {
    assert_eq!(validate_version_name("1.0.0").unwrap(), "1.0.0");
    assert_eq!(
        validate_version_name(" 2.14.3-beta.1 ").unwrap(),
        "2.14.3-beta.1"
    );
    assert!(validate_version_name("").is_err());
    assert!(validate_version_name("1.0").is_err());
    assert!(validate_version_name("v1.0.0").is_err());
    assert!(validate_version_name("1.0.0-bad/char").is_err());
}

#[test]
fn validates_changelog_and_sha256() {
    assert_eq!(validate_changelog("  Added offline maps  ").unwrap(), "Added offline maps");
    assert!(validate_changelog(&"x".repeat(9000)).is_err());

    let valid_sha = "A".repeat(64);
    assert_eq!(
        normalize_expected_sha256(Some(&valid_sha)).unwrap(),
        Some("a".repeat(64))
    );
    assert_eq!(normalize_expected_sha256(Some("   ")).unwrap(), None);
    assert!(normalize_expected_sha256(Some("not-hex")).is_err());
    assert!(normalize_expected_sha256(Some("abcd")).is_err());
}

#[test]
fn selects_recommended_artifact_by_priority() {
    let arm64 = sample_artifact("arm64-v8a");
    let arm32 = sample_artifact("armeabi-v7a");
    let universal = sample_artifact("universal");

    let all = vec![arm32.clone(), universal.clone(), arm64.clone()];
    assert_eq!(
        select_recommended_artifact(&all, Some("armeabi-v7a")).unwrap().abi,
        "armeabi-v7a"
    );
    assert_eq!(
        select_recommended_artifact(&all, Some("x86_64")).unwrap().abi,
        "arm64-v8a"
    );
    assert_eq!(
        select_recommended_artifact(&[arm32.clone(), universal.clone()], None)
            .unwrap()
            .abi,
        "universal"
    );
    assert_eq!(
        select_recommended_artifact(&[arm32], None).unwrap().abi,
        "armeabi-v7a"
    );
}

#[test]
fn builds_safe_download_filename() {
    assert_eq!(
        build_download_filename("1.2.3", "arm64-v8a"),
        "ridge-v1.2.3-arm64-v8a.apk"
    );
}
