use super::*;
use std::sync::atomic::AtomicUsize;
use std::time::Duration;

fn temp_cache_path(name: &str) -> std::path::PathBuf {
    let mut p = std::env::temp_dir();
    p.push(format!(
        "ridge_cache_test_{name}_{}.redb",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&p);
    p
}

#[tokio::test]
async fn singleflight_coalesces_and_persists_batch() {
    let path = temp_cache_path("singleflight");
    let cache = Arc::new(
        TieredTileCache::open(&path, CacheConfig::server_default()).expect("open cache"),
    );

    let fetch_calls = Arc::new(AtomicUsize::new(0));
    let mut handles = Vec::new();
    for _ in 0..8 {
        let c = Arc::clone(&cache);
        let calls = Arc::clone(&fetch_calls);
        handles.push(tokio::spawn(async move {
            c.get_or_fetch("https://example.com/1/2/3.png", move || async move {
                calls.fetch_add(1, Ordering::SeqCst);
                tokio::time::sleep(Duration::from_millis(40)).await;
                Ok::<_, &'static str>(("image/png".to_string(), Bytes::from_static(b"png-bytes")))
            })
            .await
            .unwrap()
        }));
    }

    for h in handles {
        let lookup = h.await.unwrap();
        assert_eq!(lookup.tile.data, Bytes::from_static(b"png-bytes"));
        assert_eq!(lookup.status, CacheStatus::Miss);
    }
    assert_eq!(fetch_calls.load(Ordering::SeqCst), 1);

    cache.flush().await;
    let stats = cache.stats().await.unwrap();
    assert_eq!(stats.disk_entries, 1);
    assert_eq!(stats.disk_bytes, 9);

    // Re-opening from disk should serve HitDisk
    drop(cache);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let cache2 =
        TieredTileCache::open(&path, CacheConfig::server_default()).expect("reopen cache");
    let lookup = cache2
        .get_or_fetch("https://example.com/1/2/3.png", || async {
            Err::<(String, Bytes), _>("should not fetch")
        })
        .await
        .unwrap();
    assert_eq!(lookup.status, CacheStatus::HitDisk);
    assert_eq!(lookup.tile.data, Bytes::from_static(b"png-bytes"));

    drop(cache2);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let _ = std::fs::remove_file(&path);
}

#[tokio::test]
async fn stale_if_error_serves_expired_tile_when_upstream_fails() {
    let path = temp_cache_path("stale_if_error");
    let cfg = CacheConfig {
        max_ram_bytes: 1024 * 1024,
        max_disk_bytes: 1024 * 1024,
        ttl: Duration::from_secs(0),
        stale_grace: Duration::from_secs(0),
    };
    let cache = TieredTileCache::open(&path, cfg).expect("open cache");

    let first = cache
        .get_or_fetch("https://example.com/tile.png", || async {
            Ok::<_, &'static str>(("image/png".to_string(), Bytes::from_static(b"old-tile")))
        })
        .await
        .unwrap();
    assert_eq!(first.status, CacheStatus::Miss);

    let second = cache
        .get_or_fetch("https://example.com/tile.png", || async {
            Err::<(String, Bytes), _>("upstream 503")
        })
        .await
        .unwrap();
    assert_eq!(second.status, CacheStatus::Stale);
    assert_eq!(second.tile.data, Bytes::from_static(b"old-tile"));

    drop(cache);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let _ = std::fs::remove_file(&path);
}

#[tokio::test]
async fn clear_resets_ram_disk_and_stats() {
    let path = temp_cache_path("clear");
    let cache = TieredTileCache::open(&path, CacheConfig::server_default()).expect("open cache");

    cache
        .get_or_fetch("https://example.com/a.png", || async {
            Ok::<_, &'static str>(("image/png".to_string(), Bytes::from_static(b"tile-aaaa")))
        })
        .await
        .unwrap();
    cache.flush().await;

    let before = cache.stats().await.unwrap();
    assert_eq!(before.disk_entries, 1);
    assert_eq!(before.disk_bytes, 9);

    cache.clear().await.unwrap();

    let after = cache.stats().await.unwrap();
    assert_eq!(after.ram_entries, 0);
    assert_eq!(after.disk_entries, 0);
    assert_eq!(after.disk_bytes, 0);

    drop(cache);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let _ = std::fs::remove_file(&path);
}

#[tokio::test]
async fn custom_policy_keeps_dem_tile_fresh_longer_than_default() {
    let path = temp_cache_path("policy");
    let cfg = CacheConfig {
        max_ram_bytes: 1024 * 1024,
        max_disk_bytes: 1024 * 1024,
        ttl: Duration::from_secs(0),
        stale_grace: Duration::from_secs(0),
    };
    let cache = TieredTileCache::open(&path, cfg).expect("open cache");
    let long_policy = CachePolicy::new(Duration::from_secs(3600), Duration::from_secs(3600));

    let first = cache
        .get_or_fetch_with_policy(
            "https://elevation-tiles-prod.s3.amazonaws.com/terrarium/14/1/2.png",
            long_policy,
            || async {
                Ok::<_, &'static str>(("image/png".to_string(), Bytes::from_static(b"dem-bytes")))
            },
        )
        .await
        .unwrap();
    assert_eq!(first.status, CacheStatus::Miss);

    let second = cache
        .get_or_fetch_with_policy(
            "https://elevation-tiles-prod.s3.amazonaws.com/terrarium/14/1/2.png",
            long_policy,
            || async { Err::<(String, Bytes), _>("should not refetch under long policy") },
        )
        .await
        .unwrap();
    assert_eq!(second.status, CacheStatus::HitRam);
    assert_eq!(second.tile.data, Bytes::from_static(b"dem-bytes"));

    drop(cache);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let _ = std::fs::remove_file(&path);
}
