use super::{MAX_TRAILS_ZOOM, TRAILS_TILES_URL_TEMPLATE, TrailTilesService, parse_pbf_y};
use crate::tiles::{dto::MapConfig, error::TileError, handler};
use axum::{
    Extension, Router,
    body::Body,
    http::{Request, StatusCode, header},
    routing::get,
};
use std::path::PathBuf;
use std::sync::Arc;
use tower::ServiceExt;

fn repo_trails_pmtiles_path() -> PathBuf {
    // Tests run with cwd `apps/server`, whereas the binary runs from repo root.
    let from_server_dir = PathBuf::from("../../data/trails.pmtiles");
    if from_server_dir.exists() {
        return from_server_dir;
    }
    PathBuf::from("data/trails.pmtiles")
}

fn trail_test_router(service: Arc<TrailTilesService>) -> Router {
    Router::new()
        .route(
            "/tiles/trails/{z}/{x}/{y_pbf}",
            get(handler::get_trail_tile),
        )
        .layer(Extension(service))
}

#[test]
fn parse_pbf_y_validates_extension_and_digits() {
    assert_eq!(parse_pbf_y("1401.pbf").unwrap(), 1401);
    assert_eq!(parse_pbf_y("0.pbf").unwrap(), 0);
    assert!(parse_pbf_y("1401").is_err());
    assert!(parse_pbf_y("1401.png").is_err());
    assert!(parse_pbf_y("-1.pbf").is_err());
    assert!(parse_pbf_y("abc.pbf").is_err());
}

#[tokio::test]
async fn missing_pmtiles_degrades_gracefully_and_returns_404() {
    let service =
        Arc::new(TrailTilesService::open_optional("nonexistent-dir/missing-trails.pmtiles").await);
    assert!(!service.is_available());
    assert_eq!(service.tiles_url(), None);

    let err = service.get_trail_tile(10, 568, 349).await.unwrap_err();
    assert!(matches!(err, TileError::TrailsUnavailable));

    let app = trail_test_router(service);
    let resp = app
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp.status(), StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn open_first_available_falls_back_when_primary_is_missing_or_invalid() {
    let real_path = repo_trails_pmtiles_path();
    let missing_a = PathBuf::from("nonexistent-dir/primary-trails.pmtiles");
    let missing_b = PathBuf::from("nonexistent-dir/bundled-trails.pmtiles");

    // 1. All candidates missing -> degrades cleanly to empty
    let none_service =
        TrailTilesService::open_first_available(&[missing_a.as_path(), missing_b.as_path()]).await;
    assert!(!none_service.is_available());
    assert_eq!(none_service.tiles_url(), None);

    if !real_path.exists() {
        return;
    }

    // 2. Missing primary falls back to valid bundled path
    let fallback_service =
        TrailTilesService::open_first_available(&[missing_a.as_path(), real_path.as_path()]).await;
    assert!(fallback_service.is_available());
    assert_eq!(
        fallback_service.tiles_url().as_deref(),
        Some(TRAILS_TILES_URL_TEMPLATE)
    );

    // 3. Invalid primary file falls back to valid bundled path
    let bad_path = std::env::temp_dir().join(format!(
        "ridge-invalid-trails-{}.pmtiles",
        std::process::id()
    ));
    tokio::fs::write(&bad_path, b"not-a-valid-pmtiles-archive")
        .await
        .expect("write temp corrupt archive");
    let recovered_service =
        TrailTilesService::open_first_available(&[bad_path.as_path(), real_path.as_path()]).await;
    let _ = tokio::fs::remove_file(&bad_path).await;
    assert!(recovered_service.is_available());
    assert_eq!(
        recovered_service.tiles_url().as_deref(),
        Some(TRAILS_TILES_URL_TEMPLATE)
    );
}

#[tokio::test]
async fn rejects_zoom_and_coordinate_out_of_range() {
    let service = Arc::new(TrailTilesService::empty());

    let zoom_err = service
        .get_trail_tile(MAX_TRAILS_ZOOM + 1, 0, 0)
        .await
        .unwrap_err();
    assert!(matches!(zoom_err, TileError::InvalidInput(_)));

    let coord_err = service.get_trail_tile(4, 16, 0).await.unwrap_err();
    assert!(matches!(coord_err, TileError::InvalidInput(_)));

    let app = trail_test_router(service);

    let resp_zoom = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/15/0/0.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_zoom.status(), StatusCode::BAD_REQUEST);

    let resp_ext = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.png")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_ext.status(), StatusCode::BAD_REQUEST);

    let resp_coord = app
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/4/99/0.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_coord.status(), StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn serves_real_trails_tile_empty_204_and_etag_304() {
    let path = repo_trails_pmtiles_path();
    if !path.exists() {
        return;
    }

    let service = Arc::new(
        TrailTilesService::open(&path)
            .await
            .expect("open trails.pmtiles"),
    );
    assert!(service.is_available());
    assert_eq!(
        service.tiles_url().as_deref(),
        Some(TRAILS_TILES_URL_TEMPLATE)
    );

    // Tatra Mountains / Zakopane (49.25°N, 19.95°E) at z=10 -> x=568, y=349
    let payload = service
        .get_trail_tile(10, 568, 349)
        .await
        .expect("query trail tile")
        .expect("expected Tatra Mountains tile to exist in data/trails.pmtiles");
    assert!(!payload.bytes.is_empty());
    assert!(payload.etag.starts_with("\"trails-"));
    assert!(payload.etag.ends_with("-10-568-349\""));
    if payload.gzipped {
        assert_eq!(&payload.bytes[..2], &[0x1f, 0x8b]);
    }

    // ETag must be deterministic across repeated reads
    let payload_again = service.get_trail_tile(10, 568, 349).await.unwrap().unwrap();
    assert_eq!(payload.etag, payload_again.etag);

    let app = trail_test_router(Arc::clone(&service));

    // 1. Tile hit returns 200 OK with protobuf content-type, cache-control, ETag, and gzip header
    let resp_hit = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_hit.status(), StatusCode::OK);
    assert_eq!(
        resp_hit.headers().get(header::CONTENT_TYPE).unwrap(),
        "application/x-protobuf"
    );
    assert_eq!(
        resp_hit.headers().get(header::CACHE_CONTROL).unwrap(),
        "private, max-age=604800"
    );
    let etag = resp_hit
        .headers()
        .get(header::ETAG)
        .unwrap()
        .to_str()
        .unwrap()
        .to_string();
    assert_eq!(etag, payload.etag);
    if payload.gzipped {
        assert_eq!(
            resp_hit.headers().get(header::CONTENT_ENCODING).unwrap(),
            "gzip"
        );
    }

    // 2. Conditional GET with matching If-None-Match returns 304 Not Modified
    let resp_304 = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.pbf")
                .header(header::IF_NONE_MATCH, &etag)
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_304.status(), StatusCode::NOT_MODIFIED);
    assert_eq!(resp_304.headers().get(header::ETAG).unwrap(), etag.as_str());

    // 3. Weak ETag match also returns 304 Not Modified
    let resp_weak_304 = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.pbf")
                .header(header::IF_NONE_MATCH, format!("W/{etag}"))
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_weak_304.status(), StatusCode::NOT_MODIFIED);

    // 4. Non-matching If-None-Match returns 200 OK
    let resp_miss_etag = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/568/349.pbf")
                .header(header::IF_NONE_MATCH, "\"other-etag\"")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_miss_etag.status(), StatusCode::OK);

    // 5. Empty ocean tile (10/0/0) returns 204 No Content
    let resp_empty = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/10/0/0.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_empty.status(), StatusCode::NO_CONTENT);

    // 6. Zoom below archive min_zoom (z=1) also returns 204 No Content
    let resp_low_zoom = app
        .oneshot(
            Request::builder()
                .uri("/tiles/trails/1/0/0.pbf")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(resp_low_zoom.status(), StatusCode::NO_CONTENT);
}

#[test]
fn map_config_trails_tiles_url_is_optional_and_backwards_compatible() {
    let legacy_json = r#"{
        "basemaps": [],
        "dem_url": "https://dem.example/{z}/{x}/{y}.png",
        "hiking_overlay_url": "https://hiking.example/{z}/{x}/{y}.png",
        "mtb_overlay_url": "https://mtb.example/{z}/{x}/{y}.png"
    }"#;
    let parsed: MapConfig = serde_json::from_str(legacy_json).unwrap();
    assert_eq!(parsed.trails_tiles_url, None);

    let serialized_none = serde_json::to_value(&parsed).unwrap();
    assert!(serialized_none.get("trails_tiles_url").is_none());

    let with_trails = MapConfig {
        trails_tiles_url: Some(TRAILS_TILES_URL_TEMPLATE.into()),
        ..parsed
    };
    let serialized_some = serde_json::to_value(&with_trails).unwrap();
    assert_eq!(
        serialized_some
            .get("trails_tiles_url")
            .and_then(|v| v.as_str()),
        Some(TRAILS_TILES_URL_TEMPLATE)
    );
}
