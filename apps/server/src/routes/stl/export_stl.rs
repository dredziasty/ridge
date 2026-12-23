use super::{
    dem::{MAX_GRID_POINTS, MIN_GRID_POINTS, SampledRouteDem, sample_route_dem},
    slug::{crop_from_options, project_peak_markers, sanitize_filename, stl_err},
};
use crate::{
    dem::{DemService, DemSourceMode},
    routes::error::RouteError,
};
use ridge_stl::{InlayOptions, export_inlay_part_stl};
use sqlx::PgPool;
use std::time::Instant;
use uuid::Uuid;

pub use ridge_stl::InlayPart;

pub struct ExportedInlayPart {
    pub filename: String,
    pub bytes: Vec<u8>,
}

#[allow(clippy::too_many_arguments)]
pub async fn export_route_inlay_part(
    db: &PgPool,
    dem: &DemService,
    id: Uuid,
    route_name: &str,
    route_coords: &[[f32; 2]],
    part: InlayPart,
    mut options: InlayOptions,
    dem_source: Option<DemSourceMode>,
) -> Result<ExportedInlayPart, RouteError> {
    let started = Instant::now();
    options.validate().map_err(stl_err)?;

    let target_max_grid = ((options.size_mm / options.cell_size_mm).round() as usize + 1)
        .clamp(MIN_GRID_POINTS, MAX_GRID_POINTS);
    let sampled = sample_route_dem(
        db,
        dem,
        route_name,
        route_coords,
        crop_from_options(&options),
        target_max_grid,
        false,
        dem_source,
    )
    .await?;

    let SampledRouteDem {
        route_name,
        proj,
        grid,
        route_local_m,
        water_mask: _,
        zoom,
        tile_count,
        dem_source: used_dem_source,
    } = sampled;
    project_peak_markers(&mut options, &proj);

    let cols = grid.cols;
    let rows = grid.rows;

    let (bytes, triangles) = tokio::task::spawn_blocking(move || {
        let exported = export_inlay_part_stl(&grid, &route_local_m, part, &options).map_err(stl_err)?;
        Ok::<_, RouteError>((exported.bytes, exported.triangle_count))
    })
    .await
    .map_err(|error| RouteError::Internal(format!("Inlay STL build task failed: {error}")))??;

    let suffix = match part {
        InlayPart::Base => "mapa",
        InlayPart::Insert => "trasa",
    };
    let filename = format!("{}-{suffix}.stl", sanitize_filename(&route_name));

    tracing::info!(
        route_id = %id,
        ?part,
        dem_source = used_dem_source.as_label(),
        ?zoom,
        tile_count,
        grid = format_args!("{cols}x{rows}"),
        triangles,
        bytes = bytes.len(),
        ms = started.elapsed().as_millis(),
        "Inlay STL part exported"
    );

    Ok(ExportedInlayPart { filename, bytes })
}
