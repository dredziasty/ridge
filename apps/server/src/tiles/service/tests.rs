use super::{
    providers::{to_dto, validate_provider_fields},
    proxy::{extract_tile_zoom, validate_proxy_tile_zoom},
};
use crate::tiles::repo::ProviderRow;
use ridge_core::RidgeCore;

#[test]
fn validates_provider_max_zoom_bounds() {
    let valid_url = "https://tile.openstreetmap.org/{z}/{x}/{y}.png";
    assert!(validate_provider_fields("OSM", "Standard", "raster", valid_url, 256, 1, "").is_ok());
    assert!(validate_provider_fields("OSM", "Standard", "raster", valid_url, 256, 19, "").is_ok());
    assert!(validate_provider_fields("OSM", "Standard", "raster", valid_url, 512, 22, "").is_ok());

    assert!(validate_provider_fields("OSM", "Standard", "raster", valid_url, 256, 0, "").is_err());
    assert!(validate_provider_fields("OSM", "Standard", "raster", valid_url, 256, 23, "").is_err());
}

#[test]
fn validates_provider_tile_size_and_url() {
    let osm = "https://tile.openstreetmap.org/{z}/{x}/{y}.png";
    let esri = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}";
    let freemap = "https://outdoor.tiles.freemap.sk/{z}/{x}/{y}@2x";
    let vector = "https://tiles.example.com/styles/outdoor/style.json";

    assert!(validate_provider_fields("Esri", "Sat", "raster", esri, 256, 18, "© Esri").is_ok());
    assert!(validate_provider_fields("Freemap", "Topo", "raster", freemap, 256, 16, "").is_ok());
    assert!(validate_provider_fields("Vec", "Custom", "vector", vector, 512, 20, "").is_ok());

    assert!(validate_provider_fields("OSM", "Std", "raster", osm, 128, 18, "").is_err());
    assert!(
        validate_provider_fields(
            "OSM",
            "Std",
            "raster",
            "http://tile.openstreetmap.org/{z}/{x}/{y}.png",
            256,
            18,
            ""
        )
        .is_err()
    );
    assert!(
        validate_provider_fields(
            "Broken",
            "Std",
            "raster",
            "https://tile.openstreetmap.org/static.png",
            256,
            18,
            ""
        )
        .is_err()
    );
    assert!(validate_provider_fields("OSM", "Std", "geojson", osm, 256, 18, "").is_err());
}

#[test]
fn extracts_and_guards_proxy_tile_zoom() {
    assert_eq!(
        extract_tile_zoom("https://tile.openstreetmap.org/19/291180/179264.png"),
        Some(19)
    );
    assert_eq!(
        extract_tile_zoom("https://outdoor.tiles.freemap.sk/16/36397/22408@2x"),
        Some(16)
    );
    assert_eq!(
        extract_tile_zoom(
            "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/18/89632/145590"
        ),
        Some(18)
    );
    assert_eq!(
        extract_tile_zoom("https://example.com/tiles?z=21&x=1&y=2"),
        Some(21)
    );
    assert_eq!(
        extract_tile_zoom("https://tiles.example.com/style.json"),
        None
    );

    assert!(validate_proxy_tile_zoom("https://tile.openstreetmap.org/22/1/2.png").is_ok());
    assert!(validate_proxy_tile_zoom("https://tile.openstreetmap.org/23/1/2.png").is_err());
    assert!(
        validate_proxy_tile_zoom(
            "https://elevation-tiles-prod.s3.amazonaws.com/terrarium/13/4549/2801.png"
        )
        .is_ok()
    );
    assert!(
        validate_proxy_tile_zoom(
            "https://elevation-tiles-prod.s3.amazonaws.com/terrarium/14/9098/5602.png"
        )
        .is_err()
    );
}

#[test]
fn updates_allowed_hosts_when_provider_url_changes() {
    let core = RidgeCore::init("nonexistent-graph-for-unit-test.bin");
    core.set_allowed_hosts_from_urls(["https://old.tiles.example/{z}/{x}/{y}.png".to_string()]);
    assert!(core.is_allowed_url("https://old.tiles.example/15/1/2.png"));
    assert!(!core.is_allowed_url("https://new.tiles.example/15/1/2.png"));

    core.set_allowed_hosts_from_urls(["https://new.tiles.example/{z}/{x}/{y}.png".to_string()]);
    assert!(!core.is_allowed_url("https://old.tiles.example/15/1/2.png"));
    assert!(core.is_allowed_url("https://new.tiles.example/15/1/2.png"));
}

#[test]
fn to_dto_preserves_max_zoom_above_14() {
    let row = ProviderRow {
        id: "osm".into(),
        name: "OpenStreetMap".into(),
        group_name: "Standard".into(),
        kind: "raster".into(),
        url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png".into(),
        tile_size: 256,
        max_zoom: 19,
        attribution: "© OSM".into(),
        enabled: true,
    };
    let dto = to_dto(row);
    assert_eq!(dto.max_zoom, 19);
}
