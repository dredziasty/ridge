use super::{
    dem::{MAX_PREVIEW_GRID_POINTS, MIN_GRID_POINTS, sample_route_dem},
    projection::DemCropParams,
};
use crate::{
    dem::{DemService, DemSourceMode, DemSourceUsed},
    routes::error::RouteError,
};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

/// Returns a compact little-endian binary DEM + local route (+ optional OSM water mask) payload:
/// Header (32 bytes): cols(u32), rows(u32), route_points(u32), flags(u32), width_m(f64), depth_m(f64)
/// flags bit 0 (1): water_mask ([u8; (cols - 1) * (rows - 1)]) is appended after route_xy_m.
/// flags bits 1..=2: DEM source used (0 = terrarium, 1 = gugik, 2 = hybrid).
#[allow(clippy::too_many_arguments)]
pub async fn export_route_dem(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    route_name: &str,
    route_coords: &[[f32; 2]],
    margin_pct: f64,
    rotation_deg: f64,
    offset_x_pct: f64,
    offset_y_pct: f64,
    square_crop: bool,
    max_grid: usize,
    dem_source: Option<DemSourceMode>,
) -> Result<(Vec<u8>, DemSourceUsed), RouteError> {
    let started = Instant::now();
    if !margin_pct.is_finite() || !(2.0..=100.0).contains(&margin_pct) {
        return Err(RouteError::InvalidInput(
            "margin_pct must be between 2 and 100".into(),
        ));
    }
    if !rotation_deg.is_finite() || !(-180.0..=180.0).contains(&rotation_deg) {
        return Err(RouteError::InvalidInput(
            "rotation_deg must be between -180 and 180".into(),
        ));
    }
    if !offset_x_pct.is_finite()
        || !(-40.0..=40.0).contains(&offset_x_pct)
        || !offset_y_pct.is_finite()
        || !(-40.0..=40.0).contains(&offset_y_pct)
    {
        return Err(RouteError::InvalidInput(
            "offset_x_pct/offset_y_pct must be between -40 and 40".into(),
        ));
    }
    let clamped_grid = max_grid.clamp(MIN_GRID_POINTS, MAX_PREVIEW_GRID_POINTS);
    let crop = DemCropParams {
        margin_pct,
        rotation_deg,
        offset_x_pct,
        offset_y_pct,
        square_crop,
    };
    let sampled = sample_route_dem(
        db,
        dem,
        route_name,
        route_coords,
        crop,
        clamped_grid,
        true,
        dem_source,
    )
    .await?;

    let cols = sampled.grid.cols;
    let rows = sampled.grid.rows;
    let route_points = sampled.route_local_m.len();
    let water_len = sampled.water_mask.as_ref().map_or(0, Vec::len);
    let flags: u32 =
        if sampled.water_mask.is_some() { 1 } else { 0 } | sampled.dem_source.to_dem_flag_bits();
    let mut bytes = Vec::with_capacity(32 + cols * rows * 4 + route_points * 8 + water_len);

    bytes.extend_from_slice(&(cols as u32).to_le_bytes());
    bytes.extend_from_slice(&(rows as u32).to_le_bytes());
    bytes.extend_from_slice(&(route_points as u32).to_le_bytes());
    bytes.extend_from_slice(&flags.to_le_bytes());
    bytes.extend_from_slice(&sampled.grid.width_m.to_le_bytes());
    bytes.extend_from_slice(&sampled.grid.depth_m.to_le_bytes());

    for elev in &sampled.grid.elevations_m {
        bytes.extend_from_slice(&(*elev as f32).to_le_bytes());
    }
    for &[x, y] in &sampled.route_local_m {
        bytes.extend_from_slice(&(x as f32).to_le_bytes());
        bytes.extend_from_slice(&(y as f32).to_le_bytes());
    }
    if let Some(mask) = &sampled.water_mask {
        bytes.extend_from_slice(mask);
    }

    tracing::info!(
        route_id = %id,
        dem_source = sampled.dem_source.as_label(),
        zoom = ?sampled.zoom,
        tile_count = sampled.tile_count,
        grid = format_args!("{cols}x{rows}"),
        has_water_mask = sampled.water_mask.is_some(),
        bytes = bytes.len(),
        ms = started.elapsed().as_millis(),
        "Route DEM sampled for preview"
    );

    Ok((bytes, sampled.dem_source))
}
