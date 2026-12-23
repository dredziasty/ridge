use ridge_stl::{
    ColorOptions, HeightGrid, InlayOptions, InlayPart, MaterialMesh, MaterialPalette,
    build_multicolor_inlay_model, export_inlay_base_3mf, export_inlay_bundle_zip,
    export_inlay_part_stl,
};

/// Upper grid dimension allowed in browser WASM (matches server `MAX_PREVIEW_GRID_POINTS`).
pub const MAX_WASM_GRID_DIM: usize = 320;
/// Upper total grid point count allowed in browser WASM (`320 * 320`).
pub const MAX_WASM_GRID_POINTS: usize = MAX_WASM_GRID_DIM * MAX_WASM_GRID_DIM;
/// Upper route polyline vertex count allowed in browser WASM.
pub const MAX_WASM_ROUTE_POINTS: usize = 50_000;
/// Upper physical model span allowed in browser WASM (mm).
pub const MAX_WASM_MODEL_SIZE_MM: f64 = 350.0;

pub(crate) fn decode_inputs(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
) -> Result<(HeightGrid, Vec<[f64; 2]>), String> {
    let cols_usize = cols as usize;
    let rows_usize = rows as usize;
    if cols_usize < 4 || rows_usize < 4 {
        return Err("Height grid must be at least 4x4".into());
    }
    if cols_usize > MAX_WASM_GRID_DIM || rows_usize > MAX_WASM_GRID_DIM {
        return Err(format!(
            "Grid dimensions {cols_usize}x{rows_usize} exceed WASM limit {MAX_WASM_GRID_DIM}x{MAX_WASM_GRID_DIM}"
        ));
    }
    let expected_points = cols_usize
        .checked_mul(rows_usize)
        .ok_or_else(|| "Grid dimensions overflow".to_string())?;
    if expected_points > MAX_WASM_GRID_POINTS {
        return Err(format!(
            "Grid point count {expected_points} exceeds WASM limit {MAX_WASM_GRID_POINTS}"
        ));
    }
    if elevations_m.len() != expected_points {
        return Err("Height grid length does not match cols * rows".into());
    }
    if !width_m.is_finite() || !depth_m.is_finite() || width_m <= 0.0 || depth_m <= 0.0 {
        return Err("Height grid physical dimensions must be positive".into());
    }
    if !route_xy_m.len().is_multiple_of(2) {
        return Err("route_xy_m length must be even".into());
    }
    let route_points = route_xy_m.len() / 2;
    if route_points < 2 {
        return Err("Route needs at least 2 coordinates".into());
    }
    if route_points > MAX_WASM_ROUTE_POINTS {
        return Err(format!(
            "Route point count {route_points} exceeds WASM limit {MAX_WASM_ROUTE_POINTS}"
        ));
    }

    let grid = HeightGrid {
        cols: cols_usize,
        rows: rows_usize,
        width_m,
        depth_m,
        elevations_m: elevations_m.iter().map(|&v| f64::from(v)).collect(),
    };
    let route_local_m = route_xy_m
        .as_chunks::<2>()
        .0
        .iter()
        .map(|&[x, y]| [f64::from(x), f64::from(y)])
        .collect();

    Ok((grid, route_local_m))
}

pub(crate) fn decode_water_mask(
    cols: usize,
    rows: usize,
    water_mask: &[u8],
) -> Result<Option<&[u8]>, String> {
    if water_mask.is_empty() {
        return Ok(None);
    }
    let expected = (cols - 1) * (rows - 1);
    if water_mask.len() != expected {
        return Err("water_mask length must equal (cols - 1) * (rows - 1)".into());
    }
    Ok(Some(water_mask))
}

pub(crate) fn parse_inlay_options(options_json: &str) -> Result<InlayOptions, String> {
    let options: InlayOptions =
        serde_json::from_str(options_json).map_err(|err| format!("Invalid inlay options: {err}"))?;
    options.validate().map_err(|err| err.to_string())?;
    if options.size_mm > MAX_WASM_MODEL_SIZE_MM {
        return Err(format!(
            "size_mm {:.1} exceeds WASM limit {MAX_WASM_MODEL_SIZE_MM:.1}",
            options.size_mm
        ));
    }
    Ok(options)
}

pub(crate) fn parse_color_options(colors_json: &str) -> Result<ColorOptions, String> {
    if colors_json.trim().is_empty() {
        return Ok(ColorOptions::default());
    }
    serde_json::from_str(colors_json).map_err(|err| format!("Invalid color options: {err}"))
}

pub(crate) fn parse_palette(palette_json: &str) -> Result<MaterialPalette, String> {
    if palette_json.trim().is_empty() {
        return Ok(MaterialPalette::default());
    }
    serde_json::from_str(palette_json).map_err(|err| format!("Invalid material palette: {err}"))
}

pub(crate) fn parse_inlay_part(part: &str) -> Result<InlayPart, String> {
    match part {
        "base" => Ok(InlayPart::Base),
        "insert" => Ok(InlayPart::Insert),
        other => Err(format!("Unsupported inlay part: {other}")),
    }
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn export_part_stl_bytes(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    part: &str,
    options_json: &str,
) -> Result<Vec<u8>, String> {
    let parsed_part = parse_inlay_part(part)?;
    let options = parse_inlay_options(options_json)?;
    let (grid, route_local_m) =
        decode_inputs(cols, rows, width_m, depth_m, elevations_m, route_xy_m)?;

    let exported = export_inlay_part_stl(&grid, &route_local_m, parsed_part, &options)
        .map_err(|err| err.to_string())?;
    drop(grid);
    drop(route_local_m);
    Ok(exported.bytes)
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn export_3mf_bytes(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    water_mask: &[u8],
    route_name: &str,
    options_json: &str,
    colors_json: &str,
    palette_json: &str,
) -> Result<Vec<u8>, String> {
    let options = parse_inlay_options(options_json)?;
    let colors = parse_color_options(colors_json)?;
    colors.validate().map_err(|err| err.to_string())?;
    let palette = parse_palette(palette_json)?;
    let (grid, route_local_m) =
        decode_inputs(cols, rows, width_m, depth_m, elevations_m, route_xy_m)?;
    let mask_opt = decode_water_mask(grid.cols, grid.rows, water_mask)?;

    let mut model =
        build_multicolor_inlay_model(&grid, &route_local_m, &options, &colors, mask_opt)
            .map_err(|err| err.to_string())?;
    drop(grid);
    drop(route_local_m);

    model.insert = MaterialMesh::default();
    for part in &mut model.base_parts {
        part.release_normals();
    }

    let bytes = export_inlay_base_3mf(&model, &palette, route_name).map_err(|err| err.to_string())?;
    drop(model);
    Ok(bytes)
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn export_bundle_zip_bytes(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    water_mask: &[u8],
    route_name: &str,
    multicolor: bool,
    options_json: &str,
    colors_json: &str,
    palette_json: &str,
) -> Result<Vec<u8>, String> {
    let options = parse_inlay_options(options_json)?;
    let colors = parse_color_options(colors_json)?;
    if multicolor {
        colors.validate().map_err(|err| err.to_string())?;
    }
    let palette = parse_palette(palette_json)?;
    let (grid, route_local_m) =
        decode_inputs(cols, rows, width_m, depth_m, elevations_m, route_xy_m)?;
    let mask_opt = if multicolor {
        decode_water_mask(grid.cols, grid.rows, water_mask)?
    } else {
        None
    };

    let bytes = export_inlay_bundle_zip(
        &grid,
        &route_local_m,
        route_name,
        multicolor,
        &options,
        &colors,
        &palette,
        mask_opt,
    )
    .map_err(|err| err.to_string())?;
    drop(grid);
    drop(route_local_m);
    Ok(bytes)
}
