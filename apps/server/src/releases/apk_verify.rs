use super::error::ReleaseError;
use std::fs::File;
use std::io::{Read, Seek, SeekFrom};
use std::path::Path;
use zip::ZipArchive;

const APK_SIG_BLOCK_MAGIC: &[u8; 16] = b"APK Sig Block 42";
const ZIP_EOCD_SIGNATURE: [u8; 4] = [0x50, 0x4b, 0x05, 0x06];
const MAX_EOCD_SEARCH_BYTES: u64 = 65_557;

/// Verifies that `path` is a structurally valid, signed Android APK archive.
///
/// Checks:
/// 1. Valid ZIP container with `AndroidManifest.xml` and `classes.dex` (or `classes2.dex` etc.).
/// 2. Presence of an APK signature: either APK Signature Scheme v2/v3 (`APK Sig Block 42`
///    immediately preceding the ZIP Central Directory) or JAR v1 (`META-INF/MANIFEST.MF` +
///    `META-INF/*.RSA` / `*.EC` / `*.DSA`).
pub fn verify_android_apk(path: &Path) -> Result<(), ReleaseError> {
    let mut file = File::open(path)
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to open uploaded file: {err}")))?;

    let has_v2_or_v3_sig = has_apk_signing_block(&mut file)?;
    file.seek(SeekFrom::Start(0))
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to rewind APK file: {err}")))?;

    let mut archive = ZipArchive::new(file)
        .map_err(|_| ReleaseError::InvalidApk("File is not a valid APK/ZIP archive".to_string()))?;

    let mut has_manifest = false;
    let mut has_dex = false;
    let mut has_v1_manifest = false;
    let mut has_v1_cert = false;

    for idx in 0..archive.len() {
        let entry = archive.by_index(idx).map_err(|_| {
            ReleaseError::InvalidApk("Corrupted ZIP entry inside APK archive".to_string())
        })?;
        let name = entry.name();
        if name == "AndroidManifest.xml" {
            has_manifest = true;
        } else if name == "classes.dex"
            || (name.starts_with("classes") && name.ends_with(".dex") && !name.contains('/'))
        {
            has_dex = true;
        } else if name.eq_ignore_ascii_case("META-INF/MANIFEST.MF") {
            has_v1_manifest = true;
        } else if is_v1_signature_cert(name) {
            has_v1_cert = true;
        }
    }

    if !has_manifest {
        return Err(ReleaseError::InvalidApk(
            "APK archive is missing AndroidManifest.xml".to_string(),
        ));
    }
    if !has_dex {
        return Err(ReleaseError::InvalidApk(
            "APK archive is missing compiled DEX bytecode (classes.dex)".to_string(),
        ));
    }
    if !(has_v2_or_v3_sig || (has_v1_manifest && has_v1_cert)) {
        return Err(ReleaseError::InvalidApk(
            "APK archive is unsigned (missing APK v2/v3 signing block and META-INF signature)"
                .to_string(),
        ));
    }

    Ok(())
}

fn is_v1_signature_cert(name: &str) -> bool {
    let upper = name.to_ascii_uppercase();
    upper.starts_with("META-INF/")
        && !upper["META-INF/".len()..].contains('/')
        && (upper.ends_with(".RSA") || upper.ends_with(".EC") || upper.ends_with(".DSA"))
}

fn has_apk_signing_block(file: &mut File) -> Result<bool, ReleaseError> {
    let file_len = file
        .metadata()
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to stat APK file: {err}")))?
        .len();
    if file_len < 22 {
        return Ok(false);
    }

    let search_len = file_len.min(MAX_EOCD_SEARCH_BYTES);
    let search_start = file_len - search_len;
    file.seek(SeekFrom::Start(search_start))
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to seek APK tail: {err}")))?;

    let mut tail = vec![0u8; search_len as usize];
    file.read_exact(&mut tail)
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to read APK tail: {err}")))?;

    let Some(cd_offset) = find_central_directory_offset(&tail) else {
        return Ok(false);
    };
    if cd_offset < APK_SIG_BLOCK_MAGIC.len() as u64 || cd_offset > file_len {
        return Ok(false);
    }

    file.seek(SeekFrom::Start(cd_offset - APK_SIG_BLOCK_MAGIC.len() as u64))
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to seek signing block: {err}")))?;
    let mut magic = [0u8; 16];
    file.read_exact(&mut magic)
        .map_err(|err| ReleaseError::InvalidApk(format!("Failed to read signing block: {err}")))?;

    Ok(&magic == APK_SIG_BLOCK_MAGIC)
}

fn find_central_directory_offset(tail: &[u8]) -> Option<u64> {
    if tail.len() < 22 {
        return None;
    }
    for pos in (0..=tail.len() - 22).rev() {
        if tail[pos..pos + 4] == ZIP_EOCD_SIGNATURE {
            let comment_len = u16::from_le_bytes([tail[pos + 20], tail[pos + 21]]) as usize;
            if pos + 22 + comment_len == tail.len() {
                let cd_offset = u32::from_le_bytes([
                    tail[pos + 16],
                    tail[pos + 17],
                    tail[pos + 18],
                    tail[pos + 19],
                ]);
                return Some(u64::from(cd_offset));
            }
        }
    }
    None
}

#[cfg(test)]
#[path = "apk_verify_tests.rs"]
mod tests;
