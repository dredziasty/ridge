use super::{
    base,
    context::prepare_context_unchecked_size,
    insert,
    mount::MountType,
    options::{InlayOptions, PeakMarkersOptions},
    shape::BaseShape,
};
use crate::{HeightGrid, LabelOptions, MaterialMesh, StlError, mesh_to_binary_stl};

/// Builds a compact calibration test mesh (`25×25 mm` base plate + matching route insert strip
/// laid flat beside it on `z = 0` with a 5 mm gap) using the user's exact `insert_width_mm`,
/// `clearance_mm`, `protrude_mm`, `base_mm`, and bottom mount parameters.
pub fn build_tolerance_test_mesh(
    options: &InlayOptions,
) -> Result<(MaterialMesh, [f64; 3]), StlError> {
    options.validate()?;

    let effective_mount = options.effective_mount_type();
    let test_mount = match effective_mount {
        MountType::None => MountType::None,
        MountType::Keyhole => MountType::Keyhole,
        MountType::MagnetCenter | MountType::MagnetDual | MountType::MagnetQuad => {
            MountType::MagnetCenter
        }
    };

    let block_mm = match test_mount {
        MountType::Keyhole => 28.0_f64,
        MountType::MagnetCenter => 25.0_f64.max(options.magnet_diameter_mm + 6.0),
        _ => 25.0_f64,
    };

    let target_step = 0.20_f64;
    let grid_n = ((block_mm / target_step).round() as usize + 1).clamp(96, 160);
    let grid = HeightGrid {
        cols: grid_n,
        rows: grid_n,
        width_m: block_mm,
        depth_m: block_mm,
        elevations_m: vec![0.0_f64; grid_n * grid_n],
    };

    // Gentle S-curve groove across the test block to validate both straight walls and bends.
    let pad = (options.insert_width_mm * 0.5 + options.clearance_mm + 3.2).clamp(4.0, 6.5);
    let y_lo = block_mm * 0.26;
    let y_hi = block_mm * 0.74;
    let route_local_m = vec![
        [pad, y_lo],
        [block_mm * 0.36, y_lo],
        [block_mm * 0.64, y_hi],
        [block_mm - pad, y_hi],
    ];

    let test_opts = InlayOptions {
        size_mm: block_mm,
        base_mm: options.base_mm.min(8.0),
        z_scale: 1.0,
        margin_pct: 15.0,
        insert_width_mm: options.insert_width_mm,
        clearance_mm: options.clearance_mm,
        protrude_mm: options.protrude_mm,
        magnet_enabled: test_mount.is_magnet(),
        mount_type: Some(test_mount),
        magnet_diameter_mm: options.magnet_diameter_mm,
        magnet_depth_mm: options.magnet_depth_mm,
        shape: BaseShape::RoundedRect,
        corner_radius_mm: 2.5,
        keychain_hole_enabled: false,
        keychain_hole_diameter_mm: 4.5,
        rotation_deg: 0.0,
        offset_x_pct: 0.0,
        offset_y_pct: 0.0,
        square_crop: true,
        label: LabelOptions::default(),
        peak_markers: PeakMarkersOptions::default(),
        cell_size_mm: target_step,
    };

    let ctx = prepare_context_unchecked_size(&grid, &route_local_m, &test_opts)?;
    let (base_mesh, _) = base::build_single_base_mesh(&ctx);
    let (insert_mesh, insert_height_mm) = insert::build_insert_mesh(&ctx, test_opts.protrude_mm);

    // Combine base plate and insert strip side-by-side at z = 0 (5 mm clearance between parts)
    let mut combined = MaterialMesh {
        positions: Vec::with_capacity(base_mesh.positions.len() + insert_mesh.positions.len()),
        normals: Vec::with_capacity(base_mesh.normals.len() + insert_mesh.normals.len()),
        triangle_count: base_mesh.triangle_count + insert_mesh.triangle_count,
    };
    combined.positions.extend_from_slice(&base_mesh.positions);
    combined.normals.extend_from_slice(&base_mesh.normals);

    let mut insert_min_x = f32::INFINITY;
    let mut insert_max_x = f32::NEG_INFINITY;
    for v in insert_mesh.positions.chunks_exact(3) {
        insert_min_x = insert_min_x.min(v[0]);
        insert_max_x = insert_max_x.max(v[0]);
    }
    let gap_mm = 5.0_f32;
    let shift_x = if insert_min_x.is_finite() {
        (block_mm as f32 + gap_mm) - insert_min_x
    } else {
        block_mm as f32 + gap_mm
    };

    for v in insert_mesh.positions.chunks_exact(3) {
        combined.positions.push(v[0] + shift_x);
        combined.positions.push(v[1]);
        combined.positions.push(v[2]);
    }
    combined.normals.extend_from_slice(&insert_mesh.normals);

    let total_width = if insert_max_x.is_finite() && insert_min_x.is_finite() {
        block_mm + f64::from(gap_mm) + f64::from(insert_max_x - insert_min_x)
    } else {
        block_mm
    };
    let total_height = ctx.effective_base_mm.max(insert_height_mm);

    Ok((combined, [total_width, block_mm, total_height]))
}

/// Generates a binary STL buffer for the compact tolerance & magnet-fit calibration test block.
pub fn generate_tolerance_test_stl(options: &InlayOptions) -> Result<Vec<u8>, StlError> {
    let (mesh, dims) = build_tolerance_test_mesh(options)?;
    let header = format!(
        "Ridge fit test {:.0}x{:.0}mm w={:.1} clr={:.2} pro={:.1}",
        dims[1], dims[1], options.insert_width_mm, options.clearance_mm, options.protrude_mm
    );
    mesh_to_binary_stl(&mesh, &header)
}
