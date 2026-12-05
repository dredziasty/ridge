use super::LocalPhotoStorage;
use crate::storage::{
    PhotoStorage, StorageError, photo_full_key, photo_original_key, photo_thumb_key, route_prefix,
};
use bytes::Bytes;
use uuid::Uuid;

fn temp_storage_dir(label: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!("ridge-photo-storage-test-{label}-{}", Uuid::now_v7()))
}

#[tokio::test]
async fn put_get_delete_and_delete_prefix_roundtrip() {
    let dir = temp_storage_dir("roundtrip");
    let storage = LocalPhotoStorage::new(&dir);
    let route_id = Uuid::now_v7();
    let photo_id = Uuid::now_v7();

    let full_key = photo_full_key(route_id, photo_id);
    let thumb_key = photo_thumb_key(route_id, photo_id);
    let orig_key = photo_original_key(route_id, photo_id, "jpg");

    storage
        .put(&full_key, Bytes::from_static(b"webp-full-bytes"))
        .await
        .expect("put full");
    storage
        .put(&thumb_key, Bytes::from_static(b"webp-thumb-bytes"))
        .await
        .expect("put thumb");
    storage
        .put(&orig_key, Bytes::from_static(b"orig-jpeg-bytes"))
        .await
        .expect("put orig");

    assert_eq!(
        storage.get(&full_key).await.expect("get full"),
        Bytes::from_static(b"webp-full-bytes")
    );
    assert_eq!(
        storage.get(&orig_key).await.expect("get orig"),
        Bytes::from_static(b"orig-jpeg-bytes")
    );

    storage.delete(&thumb_key).await.expect("delete thumb");
    assert!(matches!(
        storage.get(&thumb_key).await,
        Err(StorageError::NotFound)
    ));
    // Deleting missing file is idempotent.
    storage
        .delete(&thumb_key)
        .await
        .expect("idempotent delete");

    storage
        .delete_prefix(&route_prefix(route_id))
        .await
        .expect("delete route prefix");
    assert!(matches!(
        storage.get(&full_key).await,
        Err(StorageError::NotFound)
    ));
    assert!(matches!(
        storage.get(&orig_key).await,
        Err(StorageError::NotFound)
    ));

    let _ = tokio::fs::remove_dir_all(&dir).await;
}

#[tokio::test]
async fn rejects_invalid_and_traversal_keys() {
    let dir = temp_storage_dir("traversal");
    let storage = LocalPhotoStorage::new(&dir);

    for bad in [
        "",
        "/etc/passwd",
        "../secret.webp",
        "route/../secret.webp",
        "route\\file.webp",
        ".hidden/file.webp",
        "route/.tmp-file",
        "route//file.webp",
    ] {
        let put_err = storage.put(bad, Bytes::from_static(b"x")).await;
        assert!(
            matches!(put_err, Err(StorageError::InvalidKey(_))),
            "expected InvalidKey for put({bad:?}), got {put_err:?}"
        );
        let get_err = storage.get(bad).await;
        assert!(
            matches!(get_err, Err(StorageError::InvalidKey(_))),
            "expected InvalidKey for get({bad:?}), got {get_err:?}"
        );
    }
}

#[tokio::test]
async fn stats_returns_empty_when_root_directory_does_not_exist() {
    let dir = temp_storage_dir("stats-missing");
    let storage = LocalPhotoStorage::new(&dir);

    let stats = storage.stats().await.expect("stats for missing root");
    assert!(!stats.exists);
    assert_eq!(stats.total_files, 0);
    assert_eq!(stats.total_bytes, 0);
    assert_eq!(stats.route_dirs, 0);
    assert_eq!(stats.originals.files, 0);
    assert_eq!(stats.display.files, 0);
    assert_eq!(stats.thumbnails.files, 0);
    assert_eq!(stats.temp.files, 0);
    assert_eq!(stats.other.files, 0);
}

#[tokio::test]
async fn stats_classifies_files_and_counts_bytes_across_route_directories() {
    let dir = temp_storage_dir("stats-populated");
    let storage = LocalPhotoStorage::new(&dir);
    let route_a = Uuid::now_v7();
    let route_b = Uuid::now_v7();
    let photo_1 = Uuid::now_v7();
    let photo_2 = Uuid::now_v7();

    storage
        .put(&photo_original_key(route_a, photo_1, "jpg"), Bytes::from(vec![1u8; 100]))
        .await
        .expect("put orig 1");
    storage
        .put(&photo_full_key(route_a, photo_1), Bytes::from(vec![2u8; 40]))
        .await
        .expect("put full 1");
    storage
        .put(&photo_thumb_key(route_a, photo_1), Bytes::from(vec![3u8; 12]))
        .await
        .expect("put thumb 1");

    storage
        .put(&photo_original_key(route_b, photo_2, "png"), Bytes::from(vec![4u8; 250]))
        .await
        .expect("put orig 2");
    storage
        .put(&photo_full_key(route_b, photo_2), Bytes::from(vec![5u8; 60]))
        .await
        .expect("put full 2");

    // Simulate a leftover atomic temp file and an unexpected file.
    tokio::fs::write(dir.join(route_a.to_string()).join(".tmp-stale"), b"temp123")
        .await
        .expect("write tmp file");
    tokio::fs::write(dir.join(route_b.to_string()).join("notes.txt"), b"hello")
        .await
        .expect("write other file");

    let stats = storage.stats().await.expect("stats for populated dir");
    assert!(stats.exists);
    assert_eq!(stats.route_dirs, 2);
    assert_eq!(stats.originals.files, 2);
    assert_eq!(stats.originals.bytes, 350);
    assert_eq!(stats.display.files, 2);
    assert_eq!(stats.display.bytes, 100);
    assert_eq!(stats.thumbnails.files, 1);
    assert_eq!(stats.thumbnails.bytes, 12);
    assert_eq!(stats.temp.files, 1);
    assert_eq!(stats.temp.bytes, 7);
    assert_eq!(stats.other.files, 1);
    assert_eq!(stats.other.bytes, 5);
    assert_eq!(stats.total_files, 7);
    assert_eq!(stats.total_bytes, 474);

    let _ = tokio::fs::remove_dir_all(&dir).await;
}
