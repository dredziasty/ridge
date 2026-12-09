use super::{
    LocalReleaseStorage, ReleaseStorage, release_artifact_key, release_prefix,
};
use crate::storage::StorageError;
use sha2::{Digest, Sha256};
use tokio::io::AsyncReadExt;
use uuid::Uuid;

fn test_root(name: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!("ridge-release-storage-{name}-{}", Uuid::now_v7()))
}

#[tokio::test]
async fn streaming_write_commit_read_stats_and_delete() {
    let root = test_root("lifecycle");
    let storage = LocalReleaseStorage::new(&root);
    let release_id = Uuid::now_v7();
    let key = release_artifact_key("android", release_id, "arm64-v8a");

    let mut writer = storage.begin_write(1024).await.expect("begin write");
    writer.write_chunk(b"hello ").await.expect("chunk 1");
    writer.write_chunk(b"ridge apk").await.expect("chunk 2");
    let staged = writer.finish().await.expect("finish");

    let expected_sha = super::hex_lower(&Sha256::digest(b"hello ridge apk"));
    assert_eq!(staged.size_bytes, 15);
    assert_eq!(staged.sha256, expected_sha);

    storage
        .commit(&staged.temp_path, &key)
        .await
        .expect("commit");

    let (mut file, len) = storage.open_read(&key).await.expect("open read");
    assert_eq!(len, 15);
    let mut buf = Vec::new();
    file.read_to_end(&mut buf).await.expect("read");
    assert_eq!(buf, b"hello ridge apk");

    let stats = storage.stats().await.expect("stats");
    assert!(stats.exists);
    assert_eq!(stats.total_files, 1);
    assert_eq!(stats.total_bytes, 15);
    assert_eq!(stats.temp_files, 0);

    storage
        .delete_prefix(&release_prefix("android", release_id))
        .await
        .expect("delete prefix");
    assert!(matches!(
        storage.open_read(&key).await,
        Err(StorageError::NotFound)
    ));

    let _ = tokio::fs::remove_dir_all(&root).await;
}

#[tokio::test]
async fn streaming_write_enforces_size_limit_and_cleans_up_temp() {
    let root = test_root("too-large");
    let storage = LocalReleaseStorage::new(&root);

    let mut writer = storage.begin_write(10).await.expect("begin write");
    writer.write_chunk(b"12345").await.expect("first chunk");
    let err = writer.write_chunk(b"678901").await;
    assert!(matches!(err, Err(StorageError::TooLarge { max_bytes: 10 })));

    let stats = storage.stats().await.expect("stats");
    assert_eq!(stats.total_files, 0);
    assert_eq!(stats.temp_files, 0);

    let _ = tokio::fs::remove_dir_all(&root).await;
}

#[tokio::test]
async fn rejects_path_traversal_keys() {
    let root = test_root("traversal");
    let storage = LocalReleaseStorage::new(&root);

    assert!(matches!(
        storage.open_read("../secret.apk").await,
        Err(StorageError::InvalidKey(_))
    ));
    assert!(matches!(
        storage.delete("android/../../etc/passwd").await,
        Err(StorageError::InvalidKey(_))
    ));

    let _ = tokio::fs::remove_dir_all(&root).await;
}
