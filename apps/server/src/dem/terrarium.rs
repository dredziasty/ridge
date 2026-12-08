//! Unified AWS Terrarium DEM tile fetching and bilinear height sampling.

use super::{
    DEM_CACHE_POLICY, DemService, MAX_DEM_ZOOM, MAX_VALID_ELEVATION_M, MIN_VALID_ELEVATION_M,
    error::DemError,
};
use image::{ImageFormat, RgbaImage};
use ridge_cache::TieredTileCache;
use ridge_core::{
    RidgeCore,
    map::{TileCoord, format_tile_url, lon_lat_to_tile},
    tiles::DEM_URL,
};
use std::collections::{HashMap, HashSet};
use std::sync::Arc;

pub const MIN_PROFILE_ZOOM: u8 = 10;
pub const MIN_GRID_ZOOM: u8 = 8;
pub const MAX_DEM_TILES: u64 = 64;
const TILE_PIXELS: i64 = 256;
const DEM_FETCH_CONCURRENCY: usize = 8;

/// Samples a list of `(lon, lat)` points from AWS Terrarium tiles, stepping down zoom
/// (`13 -> 10`) if any required tile or pixel has a void.
#[tracing::instrument(name = "dem.terrarium", skip_all, fields(points = points.len()))]
pub async fn sample_points_terrarium(
    dem: &DemService,
    points: &[(f64, f64)],
) -> Result<Vec<f64>, DemError> {
    if points.is_empty() {
        return Ok(Vec::new());
    }

    for zoom in (MIN_PROFILE_ZOOM..=MAX_DEM_ZOOM).rev() {
        let mut needed_tiles: HashSet<TileCoord> = HashSet::new();
        for &(lon, lat) in points {
            collect_needed_tiles(lon, lat, zoom, &mut needed_tiles);
        }

        let tiles = match fetch_dem_tiles(dem, needed_tiles.into_iter().collect()).await {
            Ok(tiles) => tiles,
            Err(err) if err.is_missing() && zoom > MIN_PROFILE_ZOOM => {
                tracing::debug!(
                    zoom,
                    next_zoom = zoom - 1,
                    error = %err,
                    "Terrarium DEM tile unavailable at zoom; falling back"
                );
                continue;
            }
            Err(err) => return Err(err),
        };

        let mut elevations = Vec::with_capacity(points.len());
        let mut missing_err: Option<DemError> = None;
        for &(lon, lat) in points {
            match sample_height(&tiles, zoom, lon, lat) {
                Ok(h) => elevations.push(h),
                Err(err) if err.is_missing() && zoom > MIN_PROFILE_ZOOM => {
                    missing_err = Some(err);
                    break;
                }
                Err(err) => return Err(err),
            }
        }

        if let Some(err) = missing_err {
            tracing::debug!(
                zoom,
                next_zoom = zoom - 1,
                error = %err,
                "Terrarium DEM elevation void at zoom; falling back"
            );
            continue;
        }

        if zoom < MAX_DEM_ZOOM {
            tracing::debug!(zoom, "Sampled route elevation points at fallback Terrarium zoom");
        }
        return Ok(elevations);
    }

    Err(DemError::NotFound("No elevation available for route".into()))
}

/// Samples a full 2D grid of `(lon, lat)` points (row-major `cols * rows`) from AWS Terrarium,
/// stepping down zoom (`13 -> 8`) if any tile is missing or contains a void.
pub async fn sample_grid_terrarium(
    dem: &DemService,
    bbox: (f64, f64, f64, f64),
    sample_coords: Vec<(f64, f64)>,
) -> Result<(u8, usize, Vec<f64>), DemError> {
    let (bbox_min_lon, bbox_min_lat, bbox_max_lon, bbox_max_lat) = bbox;
    let mut max_zoom_try = MAX_DEM_ZOOM;

    loop {
        let (zoom, tile_coords) = select_dem_tiles(
            bbox_min_lon,
            bbox_max_lon,
            bbox_min_lat,
            bbox_max_lat,
            max_zoom_try,
        )?;
        let tile_count = tile_coords.len();
        let tiles = match fetch_dem_tiles(dem, tile_coords).await {
            Ok(tiles) => tiles,
            Err(err) if err.is_missing() && zoom > MIN_GRID_ZOOM => {
                tracing::debug!(
                    zoom,
                    next_zoom = zoom - 1,
                    error = %err,
                    "STL Terrarium DEM tile unavailable at zoom; falling back"
                );
                max_zoom_try = zoom - 1;
                continue;
            }
            Err(err) => return Err(err),
        };

        let coords_clone = sample_coords.clone();
        let sampled = tokio::task::spawn_blocking(move || -> Result<Vec<f64>, DemError> {
            let mut elevations_m = Vec::with_capacity(coords_clone.len());
            for (lon, lat) in coords_clone {
                elevations_m.push(sample_height(&tiles, zoom, lon, lat)?);
            }
            Ok(elevations_m)
        })
        .await
        .map_err(|error| DemError::Internal(format!("DEM sample task failed: {error}")))?;

        match sampled {
            Ok(elevations) => return Ok((zoom, tile_count, elevations)),
            Err(err) if matches!(err, DemError::NotFound(_)) && zoom > MIN_GRID_ZOOM => {
                tracing::debug!(
                    zoom,
                    next_zoom = zoom - 1,
                    error = %err,
                    "STL Terrarium DEM elevation void at zoom; falling back"
                );
                max_zoom_try = zoom - 1;
            }
            Err(err) => return Err(err),
        }
    }
}

pub fn collect_needed_tiles(lon: f64, lat: f64, zoom: u8, out: &mut HashSet<TileCoord>) {
    let (tile_x, tile_y) = lon_lat_to_tile(lon, lat, zoom);
    let world_tiles = 1_i64 << zoom;
    let max_pixel_y = world_tiles * TILE_PIXELS - 1;
    let pixel_x = tile_x * TILE_PIXELS as f64 - 0.5;
    let pixel_y = (tile_y * TILE_PIXELS as f64 - 0.5).clamp(0.0, max_pixel_y as f64);

    let left = pixel_x.floor() as i64;
    let top = pixel_y.floor() as i64;

    for y in [top, (top + 1).clamp(0, max_pixel_y)] {
        for x in [left, left + 1] {
            out.insert(TileCoord {
                z: zoom,
                x: x.div_euclid(TILE_PIXELS).rem_euclid(world_tiles) as u32,
                y: y.div_euclid(TILE_PIXELS) as u32,
            });
        }
    }
}

pub fn select_dem_tiles(
    min_lon: f64,
    max_lon: f64,
    min_lat: f64,
    max_lat: f64,
    max_zoom: u8,
) -> Result<(u8, Vec<TileCoord>), DemError> {
    let upper_zoom = max_zoom.clamp(MIN_GRID_ZOOM, MAX_DEM_ZOOM);
    for z in (MIN_GRID_ZOOM..=upper_zoom).rev() {
        let world_tiles = 1_i64 << z;
        let (tx_min_f, ty_min_f) = lon_lat_to_tile(min_lon, max_lat, z);
        let (tx_max_f, ty_max_f) = lon_lat_to_tile(max_lon, min_lat, z);

        let px_min = (tx_min_f * TILE_PIXELS as f64 - 1.0).floor() as i64;
        let px_max = (tx_max_f * TILE_PIXELS as f64 + 1.0).ceil() as i64;
        let py_min = (ty_min_f * TILE_PIXELS as f64 - 1.0)
            .clamp(0.0, (world_tiles * TILE_PIXELS - 1) as f64)
            .floor() as i64;
        let py_max = (ty_max_f * TILE_PIXELS as f64 + 1.0)
            .clamp(0.0, (world_tiles * TILE_PIXELS - 1) as f64)
            .ceil() as i64;

        let tx_min = px_min.div_euclid(TILE_PIXELS);
        let tx_max = px_max.div_euclid(TILE_PIXELS);
        let ty_min = py_min.div_euclid(TILE_PIXELS);
        let ty_max = py_max.div_euclid(TILE_PIXELS);

        let total = (tx_max - tx_min + 1)
            .max(0)
            .unsigned_abs()
            .saturating_mul((ty_max - ty_min + 1).max(0).unsigned_abs());

        if total <= MAX_DEM_TILES || z == MIN_GRID_ZOOM {
            if total > MAX_DEM_TILES * 4 {
                return Err(DemError::InvalidInput(
                    "Route area is too large for STL export".into(),
                ));
            }

            let mut coords = Vec::with_capacity(total as usize);
            for ty in ty_min..=ty_max {
                for tx in tx_min..=tx_max {
                    coords.push(TileCoord {
                        z,
                        x: tx.rem_euclid(world_tiles) as u32,
                        y: ty.clamp(0, world_tiles - 1) as u32,
                    });
                }
            }
            return Ok((z, coords));
        }
    }

    unreachable!()
}

pub async fn fetch_dem_tiles(
    dem: &DemService,
    coords: Vec<TileCoord>,
) -> Result<HashMap<TileCoord, RgbaImage>, DemError> {
    let mut tiles = HashMap::with_capacity(coords.len());

    for chunk in coords.chunks(DEM_FETCH_CONCURRENCY) {
        let mut handles = Vec::with_capacity(chunk.len());
        for &coord in chunk {
            let core = Arc::clone(&dem.core);
            let cache = Arc::clone(&dem.tile_cache);
            handles.push(tokio::spawn(async move {
                let image = load_tile(&core, &cache, coord).await?;
                Ok::<_, DemError>((coord, image))
            }));
        }

        for handle in handles {
            let (coord, image) = handle
                .await
                .map_err(|error| DemError::Internal(format!("DEM fetch task: {error}")))??;
            tiles.insert(coord, image);
        }
    }

    Ok(tiles)
}

pub fn sample_height(
    tiles: &HashMap<TileCoord, RgbaImage>,
    zoom: u8,
    lon: f64,
    lat: f64,
) -> Result<f64, DemError> {
    let (tile_x, tile_y) = lon_lat_to_tile(lon, lat, zoom);
    let world_tiles = 1_i64 << zoom;
    let max_pixel_y = world_tiles * TILE_PIXELS - 1;
    let pixel_x = tile_x * TILE_PIXELS as f64 - 0.5;
    let pixel_y = (tile_y * TILE_PIXELS as f64 - 0.5).clamp(0.0, max_pixel_y as f64);

    let left = pixel_x.floor() as i64;
    let top = pixel_y.floor() as i64;
    let fraction_x = pixel_x - left as f64;
    let fraction_y = pixel_y - top as f64;
    let mut elevation_m = 0.0;

    for (raw_y, weight_y) in [(top, 1.0 - fraction_y), (top + 1, fraction_y)] {
        let y = raw_y.clamp(0, max_pixel_y);
        for (x, weight_x) in [(left, 1.0 - fraction_x), (left + 1, fraction_x)] {
            let weight = weight_x * weight_y;
            if weight == 0.0 {
                continue;
            }

            let coord = TileCoord {
                z: zoom,
                x: x.div_euclid(TILE_PIXELS).rem_euclid(world_tiles) as u32,
                y: y.div_euclid(TILE_PIXELS) as u32,
            };
            let tile = tiles
                .get(&coord)
                .ok_or_else(|| DemError::Internal(format!("Missing DEM tile {coord:?}")))?;

            let [red, green, blue, alpha] = tile
                .get_pixel(
                    x.rem_euclid(TILE_PIXELS) as u32,
                    y.rem_euclid(TILE_PIXELS) as u32,
                )
                .0;

            let height =
                f64::from(red) * 256.0 + f64::from(green) + f64::from(blue) / 256.0 - 32_768.0;

            if alpha == 0
                || !(MIN_VALID_ELEVATION_M..=MAX_VALID_ELEVATION_M).contains(&height)
            {
                return Err(DemError::NotFound(format!("No elevation in {coord:?}")));
            }

            elevation_m += weight * height;
        }
    }

    Ok(elevation_m)
}

async fn load_tile(
    core: &Arc<RidgeCore>,
    cache: &TieredTileCache,
    coord: TileCoord,
) -> Result<RgbaImage, DemError> {
    let url = format_tile_url(DEM_URL, coord);
    let core_clone = Arc::clone(core);
    let target_url = url.clone();
    let lookup = cache
        .get_or_fetch_with_policy(&url, DEM_CACHE_POLICY, move || async move {
            let tile = core_clone.get_tile(&target_url).await?;
            Ok::<_, DemError>((tile.content_type, tile.data))
        })
        .await
        .map_err(|err| match Arc::try_unwrap(err) {
            Ok(error) => error,
            Err(shared) => DemError::Internal(shared.to_string()),
        })?;
    let bytes = lookup.tile.data;

    let image = tokio::task::spawn_blocking(move || {
        image::load_from_memory_with_format(&bytes, ImageFormat::Png)
            .map(|image| image.into_rgba8())
    })
    .await
    .map_err(|error| DemError::Internal(format!("DEM decode task: {error}")))?
    .map_err(|error| DemError::Decode(format!("Invalid DEM tile {coord:?}: {error}")))?;

    if image.dimensions() != (TILE_PIXELS as u32, TILE_PIXELS as u32) {
        return Err(DemError::Decode(format!(
            "Unexpected DEM tile size at {coord:?}"
        )));
    }

    Ok(image)
}
