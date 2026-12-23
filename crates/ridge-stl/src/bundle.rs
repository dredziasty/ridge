use crate::{InlayOptions, MountType};
#[cfg(feature = "threemf")]
use crate::{
    ColorOptions, HeightGrid, INLAY_BASE_STL_HEADER, INLAY_INSERT_STL_HEADER, InlayModel,
    MaterialMesh, MaterialPalette, StlError, build_inlay_model, build_multicolor_inlay_model,
    export_inlay_base_3mf, mesh_to_binary_stl,
};
#[cfg(feature = "threemf")]
use std::io::{Cursor, Write as _};
#[cfg(feature = "threemf")]
use zip::{CompressionMethod, ZipWriter, write::SimpleFileOptions};

/// Converts a route name into an ASCII lowercase filename slug (max 64 chars).
pub fn sanitize_filename(name: &str) -> String {
    let mut out = String::new();
    let mut prev_dash = false;

    for ch in name.chars() {
        let mapped = match ch {
            'ą' | 'Ą' => Some('a'),
            'ć' | 'Ć' => Some('c'),
            'ę' | 'Ę' => Some('e'),
            'ł' | 'Ł' => Some('l'),
            'ń' | 'Ń' => Some('n'),
            'ó' | 'Ó' => Some('o'),
            'ś' | 'Ś' => Some('s'),
            'ź' | 'Ź' | 'ż' | 'Ż' => Some('z'),
            c if c.is_ascii_alphanumeric() => Some(c.to_ascii_lowercase()),
            _ => None,
        };

        if let Some(c) = mapped {
            out.push(c);
            prev_dash = false;
        } else if !prev_dash && !out.is_empty() {
            out.push('-');
            prev_dash = true;
        }
    }

    let trimmed = out.trim_matches('-');
    if trimmed.is_empty() {
        "ridge-route".into()
    } else {
        trimmed.chars().take(64).collect()
    }
}

/// Formats the `druk-info.txt` guide embedded inside exported 3D print ZIP bundles.
#[allow(clippy::too_many_arguments)]
pub fn build_bundle_readme(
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

/// Packs the base model, route insert STL, and `druk-info.txt` into a deflated ZIP archive.
#[cfg(feature = "threemf")]
pub fn pack_bundle_zip(
    base_file_name: &str,
    base_bytes: &[u8],
    slug: &str,
    insert_bytes: &[u8],
    readme: &str,
) -> Result<Vec<u8>, StlError> {
    let mut cursor = Cursor::new(Vec::new());
    {
        let mut zip = ZipWriter::new(&mut cursor);
        let opts = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);

        zip.start_file(base_file_name, opts)
            .map_err(|e| StlError::Export(format!("ZIP start error: {e}")))?;
        zip.write_all(base_bytes)
            .map_err(|e| StlError::Export(format!("ZIP write error: {e}")))?;

        let insert_name = format!("{slug}-trasa.stl");
        zip.start_file(&insert_name, opts)
            .map_err(|e| StlError::Export(format!("ZIP start error: {e}")))?;
        zip.write_all(insert_bytes)
            .map_err(|e| StlError::Export(format!("ZIP write error: {e}")))?;

        zip.start_file("druk-info.txt", opts)
            .map_err(|e| StlError::Export(format!("ZIP start error: {e}")))?;
        zip.write_all(readme.as_bytes())
            .map_err(|e| StlError::Export(format!("ZIP write error: {e}")))?;

        zip.finish()
            .map_err(|e| StlError::Export(format!("ZIP finish error: {e}")))?;
    }
    Ok(cursor.into_inner())
}

/// Generates a complete print-ready ZIP bundle (base STL/3MF + insert STL + `druk-info.txt`),
/// dropping intermediate mesh buffers promptly to keep peak memory bounded on `wasm32`.
#[cfg(feature = "threemf")]
#[allow(clippy::too_many_arguments)]
pub fn export_inlay_bundle_zip(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    route_name: &str,
    multicolor: bool,
    options: &InlayOptions,
    colors: &ColorOptions,
    palette: &MaterialPalette,
    water_mask: Option<&[u8]>,
) -> Result<Vec<u8>, StlError> {
    let slug = sanitize_filename(route_name);
    let (base_file_name, base_bytes, insert_bytes, dims_mm, base_vol_mm3, insert_vol_mm3) =
        if multicolor {
            let mut model =
                build_multicolor_inlay_model(grid, route_local_m, options, colors, water_mask)?;
            let dims_mm = model.dimensions_mm;
            let base_vol_mm3 = model.base_volume_mm3;
            let insert_vol_mm3 = model.insert_volume_mm3;

            model.insert.release_normals();
            let insert_bytes = mesh_to_binary_stl(&model.insert, INLAY_INSERT_STL_HEADER)?;
            model.insert = MaterialMesh::default();
            for part in &mut model.base_parts {
                part.release_normals();
            }
            let base_bytes = export_inlay_base_3mf(&model, palette, route_name)?;
            drop(model);

            (
                format!("{slug}-mapa.3mf"),
                base_bytes,
                insert_bytes,
                dims_mm,
                base_vol_mm3,
                insert_vol_mm3,
            )
        } else {
            let InlayModel {
                mut base,
                mut insert,
                dimensions_mm,
                base_volume_mm3,
                insert_volume_mm3,
                ..
            } = build_inlay_model(grid, route_local_m, options)?;

            insert.release_normals();
            let insert_bytes = mesh_to_binary_stl(&insert, INLAY_INSERT_STL_HEADER)?;
            drop(insert);

            base.release_normals();
            let base_bytes = mesh_to_binary_stl(&base, INLAY_BASE_STL_HEADER)?;
            drop(base);

            (
                format!("{slug}-mapa.stl"),
                base_bytes,
                insert_bytes,
                dimensions_mm,
                base_volume_mm3,
                insert_volume_mm3,
            )
        };

    let readme = build_bundle_readme(
        route_name,
        &slug,
        &base_file_name,
        multicolor,
        dims_mm,
        base_vol_mm3,
        insert_vol_mm3,
        options,
    );
    pack_bundle_zip(&base_file_name, &base_bytes, &slug, &insert_bytes, &readme)
}
