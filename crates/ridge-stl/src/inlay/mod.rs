mod base;
mod bottom;
mod bottom_label;
mod classify;
mod context;
mod dfm;
mod insert;
mod markers;
mod mount;
mod options;
mod plaque;
mod shape;
mod tolerance_test;

pub use dfm::DfmMetrics;
pub use mount::MountType;
pub use options::{InlayOptions, PeakMarkerGeo, PeakMarkerStyle, PeakMarkersOptions};
pub use shape::BaseShape;
pub use tolerance_test::{build_tolerance_test_mesh, generate_tolerance_test_stl};

use crate::{ColorOptions, HeightGrid, MaterialMesh, StlError};
#[cfg(feature = "threemf")]
use crate::{MaterialId, MaterialPalette, threemf::export_parts_3mf};

#[derive(Debug, Clone)]
pub struct InlayModel {
    pub base: MaterialMesh,
    pub insert: MaterialMesh,
    pub groove_floor_mm: f64,
    pub dimensions_mm: [f64; 3],
    pub insert_height_mm: f64,
    pub base_volume_mm3: f64,
    pub insert_volume_mm3: f64,
    pub min_elevation_m: f64,
    pub max_elevation_m: f64,
    pub dfm: DfmMetrics,
}

#[derive(Debug, Clone)]
pub struct MultiColorInlayModel {
    /// 4-color map base parts `[Terrain, Rock, Water, Label]` with smooth route groove and bottom magnet pocket.
    pub base_parts: [MaterialMesh; 4],
    pub insert: MaterialMesh,
    pub groove_floor_mm: f64,
    pub dimensions_mm: [f64; 3],
    pub insert_height_mm: f64,
    pub base_volume_mm3: f64,
    pub insert_volume_mm3: f64,
    pub total_triangles: u32,
    pub min_elevation_m: f64,
    pub max_elevation_m: f64,
    pub dfm: DfmMetrics,
}

pub fn build_inlay_model(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    options: &InlayOptions,
) -> Result<InlayModel, StlError> {
    let ctx = context::prepare_context(grid, route_local_m, options)?;
    let (mut insert, mut insert_height_mm) = insert::build_insert_mesh(&ctx, options.protrude_mm);
    let (mut base, plaque_ext_mm) = base::build_single_base_mesh(&ctx);
    let (max_base_marker_z, max_insert_marker_z) =
        markers::append_peak_markers(&ctx, options, &mut base, &mut insert);
    insert_height_mm = insert_height_mm.max(max_insert_marker_z);
    let total_z = ctx
        .max_terrain_z
        .max(max_base_marker_z)
        .max(ctx.groove_floor_mm + insert_height_mm);
    let base_volume_mm3 = base.volume_mm3();
    let insert_volume_mm3 = insert.volume_mm3();
    let dfm = dfm::compute_dfm_metrics(&ctx, options, total_z);

    Ok(InlayModel {
        base,
        insert,
        groove_floor_mm: ctx.groove_floor_mm,
        dimensions_mm: [ctx.width_mm, ctx.depth_mm + plaque_ext_mm, total_z],
        insert_height_mm,
        base_volume_mm3,
        insert_volume_mm3,
        min_elevation_m: ctx.min_elev,
        max_elevation_m: ctx.max_elev,
        dfm,
    })
}

pub fn build_multicolor_inlay_model(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    options: &InlayOptions,
    colors: &ColorOptions,
    water_mask: Option<&[u8]>,
) -> Result<MultiColorInlayModel, StlError> {
    colors.validate()?;
    let ctx = context::prepare_context(grid, route_local_m, options)?;

    let cell_count = (grid.cols - 1) * (grid.rows - 1);
    if let Some(mask) = water_mask
        && mask.len() != cell_count
    {
        return Err(StlError::InvalidInput(
            "water_mask length must equal (cols - 1) * (rows - 1)".into(),
        ));
    }

    let cell_mat = classify::classify_base_cells(grid, &ctx, colors, water_mask);
    let (mut insert, mut insert_height_mm) = insert::build_insert_mesh(&ctx, options.protrude_mm);
    let (mut base_parts, plaque_ext_mm) =
        base::build_multicolor_base_meshes(&ctx, colors.color_depth_mm, &cell_mat);

    let (max_base_marker_z, max_insert_marker_z) =
        markers::append_peak_markers(&ctx, options, &mut base_parts[3], &mut insert);
    insert_height_mm = insert_height_mm.max(max_insert_marker_z);

    let total_z = ctx
        .max_terrain_z
        .max(max_base_marker_z)
        .max(ctx.groove_floor_mm + insert_height_mm);
    let total_triangles =
        base_parts.iter().map(|p| p.triangle_count).sum::<u32>() + insert.triangle_count;
    let base_volume_mm3: f64 = base_parts.iter().map(MaterialMesh::volume_mm3).sum();
    let insert_volume_mm3 = insert.volume_mm3();
    let dfm = dfm::compute_dfm_metrics(&ctx, options, total_z);

    Ok(MultiColorInlayModel {
        base_parts,
        insert,
        groove_floor_mm: ctx.groove_floor_mm,
        dimensions_mm: [ctx.width_mm, ctx.depth_mm + plaque_ext_mm, total_z],
        insert_height_mm,
        base_volume_mm3,
        insert_volume_mm3,
        total_triangles,
        min_elevation_m: ctx.min_elev,
        max_elevation_m: ctx.max_elev,
        dfm,
    })
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum InlayPart {
    Base,
    Insert,
}

#[derive(Debug, Clone)]
pub struct ExportedStlPart {
    pub bytes: Vec<u8>,
    pub triangle_count: u32,
}

/// Builds an inlay model and serializes the selected part (`Base` or `Insert`) to binary STL,
/// releasing unused buffers promptly to keep peak memory bounded on `wasm32`.
pub fn export_inlay_part_stl(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    part: InlayPart,
    options: &InlayOptions,
) -> Result<ExportedStlPart, StlError> {
    let InlayModel { base, insert, .. } = build_inlay_model(grid, route_local_m, options)?;
    let (mut mesh, label) = match part {
        InlayPart::Base => {
            drop(insert);
            (base, crate::INLAY_BASE_STL_HEADER)
        }
        InlayPart::Insert => {
            drop(base);
            (insert, crate::INLAY_INSERT_STL_HEADER)
        }
    };
    mesh.release_normals();
    if mesh.triangle_count == 0 {
        return Err(StlError::InvalidInput(
            "Selected part has no geometry (increase insert width or check route)".into(),
        ));
    }
    let triangle_count = mesh.triangle_count;
    let bytes = crate::mesh_to_binary_stl(&mesh, label)?;
    drop(mesh);
    Ok(ExportedStlPart {
        bytes,
        triangle_count,
    })
}

#[cfg(feature = "threemf")]
pub fn export_inlay_base_3mf(
    model: &MultiColorInlayModel,
    palette: &MaterialPalette,
    model_name: &str,
) -> Result<Vec<u8>, StlError> {
    let parts = [
        (&model.base_parts[0], MaterialId::Terrain),
        (&model.base_parts[1], MaterialId::Rock),
        (&model.base_parts[2], MaterialId::Water),
        (&model.base_parts[3], MaterialId::Label),
    ];
    export_parts_3mf(&parts, palette, model_name)
}
