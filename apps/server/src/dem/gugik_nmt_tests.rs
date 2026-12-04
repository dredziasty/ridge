use super::*;
use crate::dem::DemConfig;
use ridge_cache::{CacheConfig, TieredTileCache};
use ridge_core::RidgeCore;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;

#[test]
fn parses_valid_and_nodata_entries() {
    let raw = "150350.0 573500.0 2049.1,150379.0 573486.0 2301.4,135000.0 578000.0 0.0\n";
    let parsed = parse_point_list_response(raw, 3).expect("should parse");
    assert_eq!(parsed.len(), 3);
    assert_eq!(parsed[0], Some(2049.1));
    assert_eq!(parsed[1], Some(2301.4));
    assert_eq!(parsed[2], None);
}

#[test]
fn rejects_html_error_or_wrong_count() {
    assert!(parse_point_list_response("<html>502 Bad Gateway</html>", 2).is_none());
    assert!(parse_point_list_response("150350 573500 2049.1", 2).is_none());
}

#[tokio::test]
async fn mock_gugik_server_samples_and_caches_and_handles_nodata() {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();

    let server = tokio::spawn(async move {
        if let Ok((mut stream, _)) = listener.accept().await {
            let mut buf = [0u8; 2048];
            let _ = stream.read(&mut buf).await;
            let body = "150350.0 573500.0 2301.5,145000.0 578000.0 0.0";
            let resp = format!(
                "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
                body.len(),
                body
            );
            let _ = stream.write_all(resp.as_bytes()).await;
        }
    });

    let mut cache_path = std::env::temp_dir();
    cache_path.push(format!("ridge_gugik_nmt_test_{}.redb", std::process::id()));
    let _ = std::fs::remove_file(&cache_path);

    let core = Arc::new(RidgeCore::init("nonexistent-graph.bin"));
    let cache = Arc::new(TieredTileCache::open(&cache_path, CacheConfig::server_default()).unwrap());
    let config = DemConfig {
        gugik_nmt_url: format!("http://{addr}/nmt/"),
        gugik_timeout: Duration::from_secs(2),
        ..DemConfig::default()
    };
    let dem = DemService::new(core, cache, config);

    let pts = vec![
        (20.009444, 49.219444),
        (20.12, 49.15),
        (10.0, 46.5),
    ];

    let first = sample_points_gugik(&dem, &pts).await;
    assert_eq!(first, vec![Some(2301.5), None, None]);

    let _ = server.await;
    let second = sample_points_gugik(&dem, &pts).await;
    assert_eq!(second, vec![Some(2301.5), None, None]);

    drop(dem);
    tokio::time::sleep(Duration::from_millis(20)).await;
    let _ = std::fs::remove_file(&cache_path);
}
