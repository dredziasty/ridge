use super::{
    dem::{MAX_GRID_POINTS, MIN_GRID_POINTS, SampledRouteDem, sample_route_dem},
    slug::{crop_from_options, project_peak_markers, sanitize_filename, stl_err},
};
use crate::{
    dem::{DemService, DemSourceMode},
    routes::error::RouteError,
};
use ridge_stl::{
    ColorOptions, InlayOptions, MaterialPalette, MountType, build_inlay_model,
    build_multicolor_inlay_model, export_inlay_base_3mf, mesh_to_binary_stl,
};
use sqlx::PgPool;
use std::io::{Cursor, Write as _};
use std::time::Instant;
use uuid::Uuid;
use zip::{CompressionMethod, ZipWriter, write::SimpleFileOptions};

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

    let slug = sanitize_filename(&route_name);
    let model_name = route_name.clone();
    let cols = grid.cols;
    let rows = grid.rows;

    let bytes = tokio::task::spawn_blocking(move || -> Result<Vec<u8>, RouteError> {
        let (base_file_name, base_bytes, insert_bytes, dims_mm, base_vol_mm3, insert_vol_mm3) =
            if multicolor {
                let model = build_multicolor_inlay_model(
                    &grid,
                    &route_local_m,
                    &options,
                    &colors,
                    water_mask.as_deref(),
                )
                .map_err(stl_err)?;
                let base_bytes =
                    export_inlay_base_3mf(&model, &palette, &model_name).map_err(stl_err)?;
                let insert_bytes =
                    mesh_to_binary_stl(&model.insert, "Ridge inlay route insert (units: mm)")
                        .map_err(stl_err)?;
                (
                    format!("{slug}-mapa.3mf"),
                    base_bytes,
                    insert_bytes,
                    model.dimensions_mm,
                    model.base_volume_mm3,
                    model.insert_volume_mm3,
                )
            } else {
                let model = build_inlay_model(&grid, &route_local_m, &options).map_err(stl_err)?;
                let base_bytes =
                    mesh_to_binary_stl(&model.base, "Ridge inlay map base (units: mm)")
                        .map_err(stl_err)?;
                let insert_bytes =
                    mesh_to_binary_stl(&model.insert, "Ridge inlay route insert (units: mm)")
                        .map_err(stl_err)?;
                (
                    format!("{slug}-mapa.stl"),
                    base_bytes,
                    insert_bytes,
                    model.dimensions_mm,
                    model.base_volume_mm3,
                    model.insert_volume_mm3,
                )
            };

        let readme = build_bundle_readme(
            &model_name,
            &slug,
            &base_file_name,
            multicolor,
            dims_mm,
            base_vol_mm3,
            insert_vol_mm3,
            &options,
        );
        pack_bundle_zip(&base_file_name, &base_bytes, &slug, &insert_bytes, &readme)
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

#[allow(clippy::too_many_arguments)]
fn build_bundle_readme(
    model_name: &str,
    slug: &str,
    base_file_name: &str,
    multicolor: bool,
    dims_mm: [f64; 3],
    base_vol_mm3: f64,
    insert_vol_mm3: f64,
    options: &InlayOptions,
) -> String {
    let base_g = (base_vol_mm3 / 1000.0) * 0.48 * 1.24;
    let insert_g = (insert_vol_mm3 / 1000.0) * 1.24;
    format!(
        "Ridge — Paczka do druku 3D\n\
         ==========================\n\
         Trasa: {model_name}\n\
         Tryb: {}\n\
         Wymiary: {:.1} x {:.1} x {:.1} mm\n\
         Szacowany filament PLA: ~{:.0} g (baza {:.0} g + wkładka {:.1} g)\n\n\
         Pliki w archiwum:\n\
         - {base_file_name} (baza terenu z rowkiem)\n\
         - {slug}-trasa.stl (wyjmowana wkładka trasy)\n\n\
         Zalecenia dla slicera (Bambu Studio / OrcaSlicer / PrusaSlicer):\n\
         - Oba elementy drukuj płasko na stole (z = 0), bez podpór.\n\
         - Dysza 0.4 mm, warstwa 0.16–0.20 mm, wypełnienie bazy 15–20% (gyroid).\n\
         - Luz montażowy wkładki: {:.2} mm na stronę (szerokość wkładki {:.1} mm).\n\
         - Magnes od spodu: {}\n\
         - Oczko na brelok: {}\n",
        if multicolor {
            "Wielokolorowy (3MF / AMS)"
        } else {
            "Jednokolorowy (STL)"
        },
        dims_mm[0],
        dims_mm[1],
        dims_mm[2],
        base_g + insert_g,
        base_g,
        insert_g,
        options.clearance_mm,
        options.insert_width_mm,
        match options.effective_mount_type() {
            MountType::None => "brak (płaski spód)".into(),
            MountType::MagnetCenter => format!(
                "1× magnes centralny (Ø{:.1} mm × {:.1} mm)",
                options.magnet_diameter_mm, options.magnet_depth_mm
            ),
            MountType::MagnetDual => format!(
                "2× magnesy symetrycznie (Ø{:.1} mm × {:.1} mm)",
                options.magnet_diameter_mm, options.magnet_depth_mm
            ),
            MountType::MagnetQuad => format!(
                "4× magnesy w narożnikach (Ø{:.1} mm × {:.1} mm)",
                options.magnet_diameter_mm, options.magnet_depth_mm
            ),
            MountType::Keyhole => {
                "wieszak ścienny (keyhole slot pod wkręt/gwóźdź, bez podpór)".into()
            }
        },
        if options.keychain_hole_enabled {
            format!("tak (Ø{:.1} mm)", options.keychain_hole_diameter_mm)
        } else {
            "nie".into()
        },
    )
}

fn pack_bundle_zip(
    base_file_name: &str,
    base_bytes: &[u8],
    slug: &str,
    insert_bytes: &[u8],
    readme: &str,
) -> Result<Vec<u8>, RouteError> {
    let mut cursor = Cursor::new(Vec::new());
    {
        let mut zip = ZipWriter::new(&mut cursor);
        let opts = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);

        zip.start_file(base_file_name, opts)
            .map_err(|e| RouteError::Internal(format!("ZIP start error: {e}")))?;
        zip.write_all(base_bytes)
            .map_err(|e| RouteError::Internal(format!("ZIP write error: {e}")))?;

        let insert_name = format!("{slug}-trasa.stl");
        zip.start_file(&insert_name, opts)
            .map_err(|e| RouteError::Internal(format!("ZIP start error: {e}")))?;
        zip.write_all(insert_bytes)
            .map_err(|e| RouteError::Internal(format!("ZIP write error: {e}")))?;

        zip.start_file("druk-info.txt", opts)
            .map_err(|e| RouteError::Internal(format!("ZIP start error: {e}")))?;
        zip.write_all(readme.as_bytes())
            .map_err(|e| RouteError::Internal(format!("ZIP write error: {e}")))?;

        zip.finish()
            .map_err(|e| RouteError::Internal(format!("ZIP finish error: {e}")))?;
    }
    Ok(cursor.into_inner())
}
