use super::verify_android_apk;
use crate::releases::error::ReleaseError;
use std::io::Write;
use std::path::PathBuf;
use uuid::Uuid;
use zip::ZipWriter;
use zip::write::SimpleFileOptions;

fn temp_apk_path(label: &str) -> PathBuf {
    std::env::temp_dir().join(format!("ridge-apk-verify-{label}-{}.apk", Uuid::now_v7()))
}

fn write_zip_entries(entries: &[(&str, &[u8])]) -> PathBuf {
    let path = temp_apk_path("zip");
    let file = std::fs::File::create(&path).expect("create temp zip");
    let mut writer = ZipWriter::new(file);
    let opts = SimpleFileOptions::default();
    for (name, bytes) in entries {
        writer.start_file(*name, opts).expect("start entry");
        writer.write_all(bytes).expect("write entry");
    }
    writer.finish().expect("finish zip");
    path
}

fn inject_v2_sig_block(zip_bytes: &[u8]) -> Vec<u8> {
    // Locate EOCD at tail of a fresh zip with no comment.
    let eocd_pos = zip_bytes.len() - 22;
    assert_eq!(&zip_bytes[eocd_pos..eocd_pos + 4], b"PK\x05\x06");
    let cd_offset = u32::from_le_bytes([
        zip_bytes[eocd_pos + 16],
        zip_bytes[eocd_pos + 17],
        zip_bytes[eocd_pos + 18],
        zip_bytes[eocd_pos + 19],
    ]) as usize;

    let mut sig_block = Vec::new();
    // Minimal mock APK Signing Block ending with "APK Sig Block 42" immediately before CD.
    sig_block.extend_from_slice(&[0u8; 16]);
    sig_block.extend_from_slice(b"APK Sig Block 42");

    let mut out = Vec::with_capacity(zip_bytes.len() + sig_block.len());
    out.extend_from_slice(&zip_bytes[..cd_offset]);
    out.extend_from_slice(&sig_block);
    out.extend_from_slice(&zip_bytes[cd_offset..]);

    let new_eocd_pos = out.len() - 22;
    let new_cd_offset = (cd_offset + sig_block.len()) as u32;
    out[new_eocd_pos + 16..new_eocd_pos + 20].copy_from_slice(&new_cd_offset.to_le_bytes());
    out
}

#[test]
fn accepts_v1_signed_apk() {
    let path = write_zip_entries(&[
        ("AndroidManifest.xml", b"manifest"),
        ("classes.dex", b"dex"),
        ("META-INF/MANIFEST.MF", b"Manifest-Version: 1.0\r\n"),
        ("META-INF/CERT.RSA", b"rsa-signature"),
    ]);
    let res = verify_android_apk(&path);
    let _ = std::fs::remove_file(&path);
    assert!(res.is_ok(), "expected v1 signed APK to pass, got: {res:?}");
}

#[test]
fn accepts_v2_signed_apk_without_v1_meta_inf() {
    let raw_zip = write_zip_entries(&[
        ("AndroidManifest.xml", b"manifest"),
        ("classes.dex", b"dex"),
    ]);
    let bytes = std::fs::read(&raw_zip).expect("read raw zip");
    let _ = std::fs::remove_file(&raw_zip);

    let signed_path = temp_apk_path("v2");
    std::fs::write(&signed_path, inject_v2_sig_block(&bytes)).expect("write v2 apk");
    let res = verify_android_apk(&signed_path);
    let _ = std::fs::remove_file(&signed_path);
    assert!(res.is_ok(), "expected v2 signed APK to pass, got: {res:?}");
}

#[test]
fn rejects_unsigned_apk() {
    let path = write_zip_entries(&[
        ("AndroidManifest.xml", b"manifest"),
        ("classes.dex", b"dex"),
    ]);
    let res = verify_android_apk(&path);
    let _ = std::fs::remove_file(&path);
    assert!(matches!(res, Err(ReleaseError::InvalidApk(_))));
}

#[test]
fn rejects_non_apk_zip_missing_manifest_or_dex() {
    let path = write_zip_entries(&[
        ("README.txt", b"not an apk"),
        ("META-INF/MANIFEST.MF", b"v1"),
        ("META-INF/CERT.RSA", b"sig"),
    ]);
    let res = verify_android_apk(&path);
    let _ = std::fs::remove_file(&path);
    assert!(matches!(res, Err(ReleaseError::InvalidApk(_))));
}

#[test]
fn rejects_non_zip_binary() {
    let path = temp_apk_path("garbage");
    std::fs::write(&path, b"not a zip archive at all").expect("write garbage");
    let res = verify_android_apk(&path);
    let _ = std::fs::remove_file(&path);
    assert!(matches!(res, Err(ReleaseError::InvalidApk(_))));
}
