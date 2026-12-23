use crate::export::{
    MAX_WASM_GRID_DIM, MAX_WASM_ROUTE_POINTS, export_3mf_bytes, export_bundle_zip_bytes,
    export_part_stl_bytes,
};
use ridge_stl::{
    ColorOptions, INLAY_BASE_STL_HEADER, INLAY_INSERT_STL_HEADER, InlayOptions, MaterialPalette,
};
use std::io::{Cursor, Read as _};
use zip::ZipArchive;

fn sample_grid_f32() -> (u32, u32, f64, f64, Vec<f32>, Vec<f32>) {
    let cols = 64_usize;
    let rows = 48_usize;
    let mut elevations_m = Vec::with_capacity(cols * rows);
    for r in 0..rows {
        for c in 0..cols {
            let u = c as f64 / (cols - 1) as f64;
            let v = r as f64 / (rows - 1) as f64;
            let elev =
                700.0 + 400.0 * (u * std::f64::consts::PI).sin() * (v * std::f64::consts::PI).sin();
            elevations_m.push(elev as f32);
        }
    }
    let route_xy_m = vec![600.0_f32, 500.0, 2_000.0, 1_500.0, 3_200.0, 2_300.0];
    (cols as u32, rows as u32, 4_000.0, 3_000.0, elevations_m, route_xy_m)
}

#[test]
fn wasm_export_part_stl_emits_expected_headers_for_base_and_insert() {
    let (cols, rows, width_m, depth_m, elevations_m, route_xy_m) = sample_grid_f32();
    let opts_json = serde_json::to_string(&InlayOptions::default()).unwrap();

    let base_stl = export_part_stl_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        "base",
        &opts_json,
    )
    .unwrap();
    assert!(base_stl.starts_with(INLAY_BASE_STL_HEADER.as_bytes()));
    let base_tris = u32::from_le_bytes(base_stl[80..84].try_into().unwrap()) as usize;
    assert_eq!(base_stl.len(), 84 + base_tris * 50);

    let insert_stl = export_part_stl_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        "insert",
        &opts_json,
    )
    .unwrap();
    assert!(insert_stl.starts_with(INLAY_INSERT_STL_HEADER.as_bytes()));
    let insert_tris = u32::from_le_bytes(insert_stl[80..84].try_into().unwrap()) as usize;
    assert_eq!(insert_stl.len(), 84 + insert_tris * 50);

    let bad = export_part_stl_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        "unknown",
        &opts_json,
    );
    assert!(bad.is_err());
}

#[test]
fn wasm_export_3mf_and_bundle_zip_produce_valid_archives() {
    let (cols, rows, width_m, depth_m, elevations_m, route_xy_m) = sample_grid_f32();
    let opts_json = serde_json::to_string(&InlayOptions::default()).unwrap();
    let colors = ColorOptions {
        rock_min_elevation_m: 920.0,
        water_level_pct: 10.0,
        ..ColorOptions::default()
    };
    let colors_json = serde_json::to_string(&colors).unwrap();
    let palette = MaterialPalette {
        terrain: "#445566".into(),
        rock: "#778899".into(),
        water: "#1122aa".into(),
        label: "#ffffff".into(),
    };
    let palette_json = serde_json::to_string(&palette).unwrap();

    let threemf = export_3mf_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        &[],
        "Śnieżka 1603m",
        &opts_json,
        &colors_json,
        &palette_json,
    )
    .unwrap();
    let mut mf_zip = ZipArchive::new(Cursor::new(threemf)).unwrap();
    let mut model_xml = String::new();
    mf_zip
        .by_name("3D/3dmodel.model")
        .unwrap()
        .read_to_string(&mut model_xml)
        .unwrap();
    assert!(model_xml.contains("displaycolor=\"#445566FF\""));
    assert!(model_xml.contains("displaycolor=\"#1122AAFF\""));
    assert!(model_xml.contains("name=\"Śnieżka 1603m\""));

    let bundle_mc = export_bundle_zip_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        &[],
        "Śnieżka 1603m",
        true,
        &opts_json,
        &colors_json,
        &palette_json,
    )
    .unwrap();
    let mut zip_mc = ZipArchive::new(Cursor::new(bundle_mc)).unwrap();
    assert!(zip_mc.by_name("sniezka-1603m-mapa.3mf").is_ok());
    assert!(zip_mc.by_name("sniezka-1603m-trasa.stl").is_ok());
    let mut readme = String::new();
    zip_mc
        .by_name("druk-info.txt")
        .unwrap()
        .read_to_string(&mut readme)
        .unwrap();
    assert!(readme.contains("Trasa: Śnieżka 1603m"));
    assert!(readme.contains("Wielokolorowy (3MF / AMS)"));
    assert!(readme.contains("- sniezka-1603m-mapa.3mf"));

    let bundle_single = export_bundle_zip_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &route_xy_m,
        &[],
        "Śnieżka 1603m",
        false,
        &opts_json,
        "",
        "",
    )
    .unwrap();
    let mut zip_single = ZipArchive::new(Cursor::new(bundle_single)).unwrap();
    assert!(zip_single.by_name("sniezka-1603m-mapa.stl").is_ok());
    assert!(zip_single.by_name("sniezka-1603m-trasa.stl").is_ok());
    assert!(zip_single.by_name("druk-info.txt").is_ok());
}

#[test]
fn wasm_guardrails_reject_oversized_grid_and_route() {
    let opts_json = serde_json::to_string(&InlayOptions::default()).unwrap();

    let oversized_dim = (MAX_WASM_GRID_DIM + 1) as u32;
    let err = export_part_stl_bytes(
        oversized_dim,
        32,
        1_000.0,
        1_000.0,
        &[],
        &[0.0, 0.0, 500.0, 500.0],
        "base",
        &opts_json,
    )
    .unwrap_err();
    assert!(err.contains("exceed WASM limit"), "got: {err}");

    let (cols, rows, width_m, depth_m, elevations_m, _) = sample_grid_f32();
    let huge_route = vec![100.0_f32; (MAX_WASM_ROUTE_POINTS + 1) * 2];
    let route_err = export_part_stl_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        &elevations_m,
        &huge_route,
        "base",
        &opts_json,
    )
    .unwrap_err();
    assert!(route_err.contains("exceeds WASM limit"), "got: {route_err}");
}
