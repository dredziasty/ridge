use super::{
    dem::{MAX_GRID_POINTS, MIN_GRID_POINTS, SampledRouteDem, sample_route_dem},
    slug::{crop_from_options, project_peak_markers, sanitize_filename, stl_err},
};
use crate::{
    dem::{DemService, DemSourceMode},
    routes::error::RouteError,
};
use ridge_stl::{
    ColorOptions, InlayOptions, MaterialPalette, build_multicolor_inlay_model,
    export_inlay_base_3mf,
};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

pub struct Exported3mf {
    pub filename: String,
    pub bytes: Vec<u8>,
}

#[allow(clippy::too_many_arguments)]
pub async fn export_route_3mf(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    route_name: &str,
    route_coords: &[[f32; 2]],
    mut options: InlayOptions,
    colors: ColorOptions,
    palette: MaterialPalette,
    dem_source: Option<DemSourceMode>,
) -> Result<Exported3mf, RouteError> {
    let started = Instant::now();
    options.validate().map_err(stl_err)?;
    colors.validate().map_err(stl_err)?;

    let target_max_grid = ((options.size_mm / options.cell_size_mm).round() as usize + 1)
        .clamp(MIN_GRID_POINTS, MAX_GRID_POINTS);
    let sampled = sample_route_dem(
        db,
        dem,
        route_name,
        route_coords,
        crop_from_options(&options),
        target_max_grid,
        true,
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

    let cols = grid.cols;
    let rows = grid.rows;
    let model_name = route_name.clone();

    let (bytes, total_triangles, dims_mm) = tokio::task::spawn_blocking(move || {
        let model = build_multicolor_inlay_model(
            &grid,
            &route_local_m,
            &options,
            &colors,
            water_mask.as_deref(),
        )
        .map_err(stl_err)?;
        let bytes = export_inlay_base_3mf(&model, &palette, &model_name).map_err(stl_err)?;
        Ok::<_, RouteError>((bytes, model.total_triangles, model.dimensions_mm))
    })
    .await
    .map_err(|error| RouteError::Internal(format!("3MF build task failed: {error}")))??;

    let filename = format!("{}-mapa.3mf", sanitize_filename(&route_name));

    tracing::info!(
        route_id = %id,
        dem_source = used_dem_source.as_label(),
        ?zoom,
        tile_count,
        grid = format_args!("{cols}x{rows}"),
        triangles = total_triangles,
        dims_mm = format_args!("{:.1}x{:.1}x{:.1}", dims_mm[0], dims_mm[1], dims_mm[2]),
        bytes = bytes.len(),
        ms = started.elapsed().as_millis(),
        "Multicolor magnet 3MF exported"
    );

    Ok(Exported3mf { filename, bytes })
}
