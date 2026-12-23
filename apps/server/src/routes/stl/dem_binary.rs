use super::{
    dem::{MAX_PREVIEW_GRID_POINTS, MIN_GRID_POINTS, SampledRouteDem, sample_route_dem},
    places::find_route_places,
    projection::{DemCropParams, build_local_projection},
};
use crate::{
    dem::{DemService, DemSourceMode, DemSourceUsed},
    routes::{error::RouteError, export_dto::RoutePlacesResponse},
};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

#[derive(Debug, Clone, Copy)]
pub struct EphemeralTerrainParams {
    pub margin_pct: f64,
    pub rotation_deg: f64,
    pub offset_x_pct: f64,
    pub offset_y_pct: f64,
    pub square_crop: bool,
    pub max_grid: usize,
    pub max_span_m: f64,
    pub places_limit: usize,
}

pub struct EphemeralTerrain {
    pub dem_bytes: Vec<u8>,
    pub dem_source: DemSourceUsed,
    pub places: RoutePlacesResponse,
}

pub(super) fn validate_crop_params(
    margin_pct: f64,
    rotation_deg: f64,
    offset_x_pct: f64,
    offset_y_pct: f64,
) -> Result<(), RouteError> {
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
    Ok(())
}

pub(super) fn encode_sampled_dem(sampled: &SampledRouteDem) -> Vec<u8> {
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

    bytes
}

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
    validate_crop_params(margin_pct, rotation_deg, offset_x_pct, offset_y_pct)?;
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
    let bytes = encode_sampled_dem(&sampled);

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

/// Samples a bounded, Terrarium-only ephemeral DEM + read-only OSM water mask and places
/// for unauthenticated demo mode without persisting anything or invoking live GUGiK WCS/NMT.
pub async fn export_ephemeral_terrain(
    db: &PgPool,
    dem: &DemService,
    route_coords: &[[f32; 2]],
    params: EphemeralTerrainParams,
) -> Result<EphemeralTerrain, RouteError> {
    let started = Instant::now();
    if route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }
    validate_crop_params(
        params.margin_pct,
        params.rotation_deg,
        params.offset_x_pct,
        params.offset_y_pct,
    )?;

    let crop = DemCropParams {
        margin_pct: params.margin_pct,
        rotation_deg: params.rotation_deg,
        offset_x_pct: params.offset_x_pct,
        offset_y_pct: params.offset_y_pct,
        square_crop: params.square_crop,
    };
    let (proj, _) = build_local_projection(route_coords, crop)?;
    let max_crop_span_m = proj.width_m.max(proj.depth_m);
    if max_crop_span_m > params.max_span_m {
        return Err(RouteError::InvalidInput(format!(
            "Terrain crop span ({:.1} km) exceeds maximum allowed {:.0} km",
            max_crop_span_m / 1000.0,
            params.max_span_m / 1000.0
        )));
    }

    let clamped_grid = params
        .max_grid
        .clamp(MIN_GRID_POINTS, MAX_PREVIEW_GRID_POINTS);
    let sampled = sample_route_dem(
        db,
        dem,
        "demo",
        route_coords,
        crop,
        clamped_grid,
        true,
        Some(DemSourceMode::Terrarium),
    )
    .await?;

    let cols = sampled.grid.cols;
    let rows = sampled.grid.rows;
    let dem_bytes = encode_sampled_dem(&sampled);
    let places = find_route_places(
        db,
        route_coords,
        params.margin_pct,
        params.rotation_deg,
        params.offset_x_pct,
        params.offset_y_pct,
        params.square_crop,
        params.places_limit,
    )
    .await?;

    tracing::info!(
        dem_source = sampled.dem_source.as_label(),
        zoom = ?sampled.zoom,
        tile_count = sampled.tile_count,
        grid = format_args!("{cols}x{rows}"),
        has_water_mask = sampled.water_mask.is_some(),
        places = places.items.len(),
        bytes = dem_bytes.len(),
        ms = started.elapsed().as_millis(),
        "Ephemeral demo terrain sampled"
    );

    Ok(EphemeralTerrain {
        dem_bytes,
        dem_source: sampled.dem_source,
        places,
    })
}
