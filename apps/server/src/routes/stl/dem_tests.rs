use super::sample_route_dem;
use super::super::dem_binary::{
    EphemeralTerrainParams, encode_sampled_dem, export_ephemeral_terrain,
};
use super::super::projection::DemCropParams;
use crate::dem::{
    DEM_CACHE_POLICY, DemConfig, DemService, DemSourceMode, DemSourceUsed,
    terrarium::select_dem_tiles,
};
use crate::routes::error::RouteError;
use axum::{Router, http::StatusCode, routing::get};
use bytes::Bytes;
use image::{ImageFormat, Rgba, RgbaImage};
use ridge_cache::{CacheConfig, TieredTileCache};
use ridge_core::{
    RidgeCore,
    map::format_tile_url,
    routing::{RoutingEngine, TrailGraph},
    tiles::DEM_URL,
};
use sqlx::postgres::PgPoolOptions;
use std::io::Cursor;
use std::sync::{
    Arc,
    atomic::{AtomicUsize, Ordering},
};
use tokio::net::TcpListener;

fn encode_flat_terrarium_png(elevation_m: f64) -> Vec<u8> {
    let raw = ((elevation_m + 32_768.0) * 256.0).round() as u32;
    let r = ((raw >> 16) & 0xff) as u8;
    let g = ((raw >> 8) & 0xff) as u8;
    let b = (raw & 0xff) as u8;
    let img = RgbaImage::from_pixel(256, 256, Rgba([r, g, b, 255]));
    let mut buf = Vec::new();
    img.write_to(&mut Cursor::new(&mut buf), ImageFormat::Png)
        .expect("encode png");
    buf
}

fn empty_core() -> Arc<RidgeCore> {
    let graph = TrailGraph {
        coords: vec![[20.0, 49.25]],
        offsets: vec![0, 0],
        targets: vec![],
        weights: vec![],
    };
    Arc::new(RidgeCore::from_routing_engine(RoutingEngine::from_graph(
        graph,
    )))
}

#[tokio::test]
async fn terrarium_override_never_calls_gugik_wcs_inside_poland() {
    let wcs_hits = Arc::new(AtomicUsize::new(0));
    let hits_clone = Arc::clone(&wcs_hits);
    let stub = Router::new().route(
        "/wcs",
        get(move || {
            let hits = Arc::clone(&hits_clone);
            async move {
                hits.fetch_add(1, Ordering::SeqCst);
                StatusCode::INTERNAL_SERVER_ERROR
            }
        }),
    );
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    tokio::spawn(async move {
        let _ = axum::serve(listener, stub).await;
    });

    let cache_path = std::env::temp_dir().join(format!(
        "ridge-demo-terrarium-test-{}.redb",
        uuid::Uuid::now_v7()
    ));
    let tile_cache = Arc::new(
        TieredTileCache::open(&cache_path, CacheConfig::server_default()).expect("open tile cache"),
    );

    // Pre-populate cached Terrarium PNG tiles covering a small Tatra Mountains route in Poland.
    let route_coords = [[20.000_f32, 49.250_f32], [20.010_f32, 49.255_f32]];
    let png_bytes = Bytes::from(encode_flat_terrarium_png(1450.0));
    let (_z, tile_coords) = select_dem_tiles(19.95, 20.06, 49.20, 49.30, 13).unwrap();
    for coord in tile_coords {
        let url = format_tile_url(DEM_URL, coord);
        let data = png_bytes.clone();
        tile_cache
            .get_or_fetch_with_policy(&url, DEM_CACHE_POLICY, move || async move {
                Ok::<_, std::io::Error>(("image/png".to_string(), data))
            })
            .await
            .expect("seed terrarium tile");
    }

    let dem_config = DemConfig {
        default_source: DemSourceMode::Auto,
        gugik_wcs_url: format!("http://{addr}/wcs"),
        ..DemConfig::default()
    };
    let dem = DemService::new(empty_core(), Arc::clone(&tile_cache), dem_config);
    let db = PgPoolOptions::new()
        .connect_lazy("postgres://ridge:ridge@127.0.0.1:1/ridge")
        .unwrap();

    let crop = DemCropParams {
        margin_pct: 15.0,
        rotation_deg: 0.0,
        offset_x_pct: 0.0,
        offset_y_pct: 0.0,
        square_crop: false,
    };

    let sampled = sample_route_dem(
        &db,
        &dem,
        "demo-tatra",
        &route_coords,
        crop,
        48,
        false,
        Some(DemSourceMode::Terrarium),
    )
    .await
    .expect("terrarium sampling should succeed from cache");

    assert_eq!(sampled.dem_source, DemSourceUsed::Terrarium);
    assert_eq!(
        wcs_hits.load(Ordering::SeqCst),
        0,
        "Terrarium mode must never call live GUGiK WCS even inside Poland"
    );

    let encoded = encode_sampled_dem(&sampled);
    assert!(encoded.len() >= 32);
    let flags = u32::from_le_bytes(encoded[12..16].try_into().unwrap());
    assert_eq!((flags >> 1) & 0x03, 0, "DEM flag bits must encode Terrarium");

    let _ = std::fs::remove_file(&cache_path);
}

#[tokio::test]
async fn ephemeral_terrain_rejects_oversized_projected_crop_span_before_db() {
    let cache_path = std::env::temp_dir().join(format!(
        "ridge-demo-span-test-{}.redb",
        uuid::Uuid::now_v7()
    ));
    let tile_cache = Arc::new(
        TieredTileCache::open(&cache_path, CacheConfig::server_default()).expect("open tile cache"),
    );
    let dem = DemService::new(empty_core(), tile_cache, DemConfig::default());
    let db = PgPoolOptions::new()
        .connect_lazy("postgres://ridge:ridge@127.0.0.1:1/ridge")
        .unwrap();

    // ~25 km north-south route, but margin_pct=100% expands projected span to ~75 km (> 40 km cap).
    let coords = [[20.0_f32, 49.00_f32], [20.0_f32, 49.225_f32]];
    let params = EphemeralTerrainParams {
        margin_pct: 100.0,
        rotation_deg: 0.0,
        offset_x_pct: 0.0,
        offset_y_pct: 0.0,
        square_crop: false,
        max_grid: 120,
        max_span_m: 40_000.0,
        places_limit: 15,
    };

    let err = export_ephemeral_terrain(&db, &dem, &coords, params)
        .await
        .err()
        .expect("oversized crop should be rejected");
    assert!(matches!(err, RouteError::InvalidInput(_)), "got {err:?}");

    let _ = std::fs::remove_file(&cache_path);
}
