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
