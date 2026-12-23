use super::{
    dem::{MAX_GRID_POINTS, MIN_GRID_POINTS, SampledRouteDem, sample_route_dem},
    slug::{crop_from_options, project_peak_markers, sanitize_filename, stl_err},
};
use crate::{
    dem::{DemService, DemSourceMode},
    routes::error::RouteError,
};
use ridge_stl::{ColorOptions, InlayOptions, MaterialPalette, export_inlay_bundle_zip};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

pub struct ExportedBundle {
    pub filename: String,
    pub bytes: Vec<u8>,
}

#[allow(clippy::too_many_arguments)]
pub async fn export_route_bundle(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    route_name: &str,
    route_coords: &[[f32; 2]],
    multicolor: bool,
    mut options: InlayOptions,
    colors: ColorOptions,
    palette: MaterialPalette,
    dem_source: Option<DemSourceMode>,
) -> Result<ExportedBundle, RouteError> {
    let started = Instant::now();
    options.validate().map_err(stl_err)?;
    if multicolor {
        colors.validate().map_err(stl_err)?;
    }

    let target_max_grid = ((options.size_mm / options.cell_size_mm).round() as usize + 1)
        .clamp(MIN_GRID_POINTS, MAX_GRID_POINTS);
    let sampled = sample_route_dem(
        db,
        dem,
        route_name,
        route_coords,
        crop_from_options(&options),
        target_max_grid,
        multicolor,
        dem_source,
    )
    .await?;

    let SampledRouteDem {
        route_name,
        proj,
        grid,
        route_local_m,
        water_mask,
        zoom,
        tile_count,
        dem_source: used_dem_source,
    } = sampled;
    project_peak_markers(&mut options, &proj);

    let model_name = route_name.clone();
    let cols = grid.cols;
    let rows = grid.rows;

    let bytes = tokio::task::spawn_blocking(move || -> Result<Vec<u8>, RouteError> {
        export_inlay_bundle_zip(
            &grid,
            &route_local_m,
            &model_name,
            multicolor,
            &options,
            &colors,
            &palette,
            water_mask.as_deref(),
        )
        .map_err(stl_err)
    })
    .await
    .map_err(|error| RouteError::Internal(format!("ZIP bundle task failed: {error}")))??;

    let filename = format!("{}-ridge.zip", sanitize_filename(&route_name));
    tracing::info!(
        route_id = %id,
        multicolor,
        dem_source = used_dem_source.as_label(),
        ?zoom,
        tile_count,
        grid = format_args!("{cols}x{rows}"),
        bytes = bytes.len(),
        ms = started.elapsed().as_millis(),
        "3D print ZIP bundle exported"
    );

    Ok(ExportedBundle { filename, bytes })
}
