use super::{
    projection::{DemCropParams, LocalProjection, build_local_projection},
    water::rasterize_water_mask,
};
use crate::{
    dem::{
        DemService, DemSourceMode, DemSourceUsed,
        blend::merge_and_feather_grid,
        crs2180::{bbox_intersects_poland, wgs84_to_puwg92},
        find_water_geojson_in_bbox,
        gugik_wcs::fetch_wcs_raster,
        terrarium::sample_grid_terrarium,
    },
    routes::error::RouteError,
};
use ridge_stl::HeightGrid;
use sqlx::PgPool;

pub(super) const MIN_GRID_POINTS: usize = 32;
pub(super) const MAX_GRID_POINTS: usize = 420;
pub(super) const MAX_PREVIEW_GRID_POINTS: usize = 320;

pub(super) struct SampledRouteDem {
    pub route_name: String,
    pub proj: LocalProjection,
    pub grid: HeightGrid,
    pub route_local_m: Vec<[f64; 2]>,
    pub water_mask: Option<Vec<u8>>,
    pub zoom: Option<u8>,
    pub tile_count: usize,
    pub dem_source: DemSourceUsed,
}

#[allow(clippy::too_many_arguments)]
pub(super) async fn sample_route_dem(
    db: &PgPool,
    dem: &DemService,
    route_name: &str,
    route_coords: &[[f32; 2]],
    crop: DemCropParams,
    target_max_grid: usize,
    include_water: bool,
    dem_source_override: Option<DemSourceMode>,
) -> Result<SampledRouteDem, RouteError> {
    if route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }

    let (proj, route_local_m) = build_local_projection(route_coords, crop)?;
    let bbox = proj.lon_lat_bounds();
    let (bbox_min_lon, bbox_min_lat, bbox_max_lon, bbox_max_lat) = bbox;

    let water_geometries = if include_water {
        find_water_geojson_in_bbox(db, bbox_min_lon, bbox_min_lat, bbox_max_lon, bbox_max_lat)
            .await?
    } else {
        None
    };

    let max_span_m = proj.width_m.max(proj.depth_m);
    let cols = (((proj.width_m / max_span_m) * (target_max_grid - 1) as f64).round() as usize + 1)
        .clamp(MIN_GRID_POINTS, target_max_grid);
    let rows = (((proj.depth_m / max_span_m) * (target_max_grid - 1) as f64).round() as usize + 1)
        .clamp(MIN_GRID_POINTS, target_max_grid);

    let sample_coords: Vec<(f64, f64)> = tokio::task::spawn_blocking(move || {
        let mut coords = Vec::with_capacity(cols * rows);
        for r in 0..rows {
            let y_local = (r as f64 / (rows - 1) as f64) * proj.depth_m;
            for c in 0..cols {
                let x_local = (c as f64 / (cols - 1) as f64) * proj.width_m;
                coords.push(proj.unproject(x_local, y_local));
            }
        }
        coords
    })
    .await
    .map_err(|error| RouteError::Internal(format!("Grid coord task failed: {error}")))?;

    let effective_mode = dem.effective_mode(dem_source_override);
    let intersects_pl =
        bbox_intersects_poland(bbox_min_lon, bbox_min_lat, bbox_max_lon, bbox_max_lat);

    let (zoom, tile_count, elevations_m, dem_source) =
        if effective_mode == DemSourceMode::Auto && intersects_pl {
            let target_pixel_m = (proj.width_m / (cols - 1) as f64)
                .min(proj.depth_m / (rows - 1) as f64);
            let corners = proj.corners_lon_lat();

            if let Some(raster) = fetch_wcs_raster(dem, &corners, target_pixel_m).await {
                let coords_for_wcs = sample_coords.clone();
                let gugik_samples = tokio::task::spawn_blocking(move || {
                    coords_for_wcs
                        .into_iter()
                        .map(|(lon, lat)| raster.sample_bilinear(wgs84_to_puwg92(lon, lat)))
                        .collect::<Vec<Option<f64>>>()
                })
                .await
                .map_err(|error| {
                    RouteError::Internal(format!("GUGiK WCS sample task failed: {error}"))
                })?;

                let valid_count = gugik_samples.iter().filter(|v| v.is_some()).count();
                if valid_count == cols * rows {
                    let elevs = gugik_samples.into_iter().map(|v| v.unwrap()).collect();
                    (None, 1, elevs, DemSourceUsed::Gugik)
                } else if valid_count == 0 {
                    let (z, tiles, elevs) =
                        sample_grid_terrarium(dem, bbox, sample_coords).await?;
                    (Some(z), tiles, elevs, DemSourceUsed::Terrarium)
                } else {
                    let (z, tiles, terrarium_elevs) =
                        sample_grid_terrarium(dem, bbox, sample_coords).await?;
                    let feather_px = dem.config.feather_px;
                    let (merged, src) = tokio::task::spawn_blocking(move || {
                        merge_and_feather_grid(cols, rows, &gugik_samples, &terrarium_elevs, feather_px)
                    })
                    .await
                    .map_err(|error| {
                        RouteError::Internal(format!("DEM blend task failed: {error}"))
                    })?;
                    (Some(z), tiles + 1, merged, src)
                }
            } else {
                let (z, tiles, elevs) = sample_grid_terrarium(dem, bbox, sample_coords).await?;
                (Some(z), tiles, elevs, DemSourceUsed::Terrarium)
            }
        } else {
            let (z, tiles, elevs) = sample_grid_terrarium(dem, bbox, sample_coords).await?;
            (Some(z), tiles, elevs, DemSourceUsed::Terrarium)
        };

    let grid = HeightGrid {
        cols,
        rows,
        width_m: proj.width_m,
        depth_m: proj.depth_m,
        elevations_m,
    };

    let water_mask = if let Some(geoms) = water_geometries {
        tokio::task::spawn_blocking(move || rasterize_water_mask(&geoms, cols - 1, rows - 1, &proj))
            .await
            .map_err(|error| {
                RouteError::Internal(format!("Water rasterize task failed: {error}"))
            })
            .map(Some)?
    } else {
        None
    };

    Ok(SampledRouteDem {
        route_name: route_name.to_string(),
        proj,
        grid,
        route_local_m,
        water_mask,
        zoom,
        tile_count,
        dem_source,
    })
}

#[cfg(test)]
#[path = "dem_tests.rs"]
mod tests;
