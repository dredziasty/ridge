use super::{
    bottom_label::build_bottom_label_field,
    mount,
    options::{InlayOptions, MIN_GROOVE_DEPTH_MM, MIN_SOLID_FLOOR_MM, MIN_WALL_ABOVE_MAGNET_MM},
    shape::{self, BaseShape},
};
use crate::{HeightGrid, LabelOptions, StlError};

pub(crate) struct InlayContext {
    pub cols: usize,
    pub rows: usize,
    pub mm_per_m: f64,
    pub width_mm: f64,
    pub depth_mm: f64,
    pub step_x_mm: f64,
    pub step_y_mm: f64,
    pub min_elev: f64,
    pub max_elev: f64,
    pub max_terrain_z: f64,
    pub effective_base_mm: f64,
    pub groove_floor_mm: f64,
    pub z_terrain: Vec<f64>,
    pub f_insert: Vec<f64>,
    pub f_groove: Vec<f64>,
    pub use_magnet: bool,
    pub f_magnet: Vec<f64>,
    pub f_keyhole_cavity: Option<Vec<f64>>,
    pub magnet_depth_mm: f64,
    pub keyhole_lip_z_mm: f64,
    pub mount_pockets_placed: u8,
    pub mount_pockets_requested: u8,
    pub requested_wall_above_mount_mm: Option<f64>,
    pub base_auto_thickened: bool,
    pub label_mount_overlap: bool,
    pub label_bottom_omitted: bool,
    pub label_clipped_ratio: f64,
    pub f_footprint: Option<Vec<f64>>,
    pub f_bottom_text: Option<Vec<f64>>,
    pub bottom_text_depth_mm: f64,
    pub shape: BaseShape,
    pub label: LabelOptions,
}

pub(super) fn prepare_context(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    options: &InlayOptions,
) -> Result<InlayContext, StlError> {
    options.validate()?;
    prepare_context_unchecked_size(grid, route_local_m, options)
}

pub(crate) fn prepare_context_unchecked_size(
    grid: &HeightGrid,
    route_local_m: &[[f64; 2]],
    options: &InlayOptions,
) -> Result<InlayContext, StlError> {
    if grid.cols < 4 || grid.rows < 4 {
        return Err(StlError::InvalidInput(
            "Height grid must be at least 4x4".into(),
        ));
    }
    if grid.elevations_m.len() != grid.cols * grid.rows {
        return Err(StlError::InvalidInput(
            "Height grid length does not match cols * rows".into(),
        ));
    }
    if route_local_m.len() < 2 {
        return Err(StlError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }
    if !grid.width_m.is_finite()
        || !grid.depth_m.is_finite()
        || grid.width_m <= 0.0
        || grid.depth_m <= 0.0
    {
        return Err(StlError::InvalidInput(
            "Height grid physical dimensions must be positive".into(),
        ));
    }

    let mut min_elev = f64::INFINITY;
    let mut max_elev = f64::NEG_INFINITY;
    for &h in &grid.elevations_m {
        if !h.is_finite() {
            return Err(StlError::InvalidInput(
                "Height grid contains non-finite elevation".into(),
            ));
        }
        min_elev = min_elev.min(h);
        max_elev = max_elev.max(h);
    }

    let max_span_m = grid.width_m.max(grid.depth_m);
    let mm_per_m = options.size_mm / max_span_m;
    let width_mm = grid.width_m * mm_per_m;
    let depth_mm = grid.depth_m * mm_per_m;
    let step_x_mm = width_mm / (grid.cols - 1) as f64;
    let step_y_mm = depth_mm / (grid.rows - 1) as f64;

    let f_footprint = shape::build_footprint_field(
        grid.cols,
        grid.rows,
        width_mm,
        depth_mm,
        step_x_mm,
        step_y_mm,
        options.shape,
        options.corner_radius_mm,
        options.keychain_hole_enabled,
        options.keychain_hole_diameter_mm,
    );

    let mount_type = options.effective_mount_type();
    let mount_plan = mount::plan_mount_geometry(
        grid.cols,
        grid.rows,
        width_mm,
        depth_mm,
        step_x_mm,
        step_y_mm,
        options.shape,
        options.corner_radius_mm,
        options.keychain_hole_enabled,
        options.keychain_hole_diameter_mm,
        mount_type,
        options.magnet_diameter_mm,
        options.magnet_depth_mm,
        f_footprint.as_deref(),
    );

    let magnet_depth_mm = mount_plan.recess_depth_mm;
    let use_magnet = mount_plan.active;
    let groove_floor_mm = if use_magnet {
        (magnet_depth_mm + MIN_WALL_ABOVE_MAGNET_MM).max(MIN_SOLID_FLOOR_MM)
    } else {
        MIN_SOLID_FLOOR_MM
    };
    let effective_base_mm = options.base_mm.max(groove_floor_mm + MIN_GROOVE_DEPTH_MM);
    let base_auto_thickened = effective_base_mm > options.base_mm + 0.05;
    let requested_wall_above_mount_mm = if use_magnet {
        Some((options.base_mm - MIN_GROOVE_DEPTH_MM) - magnet_depth_mm)
    } else {
        None
    };

    let mut z_terrain = vec![0.0_f64; grid.cols * grid.rows];
    let mut max_terrain_z = 0.0_f64;
    for (dst, &elev_m) in z_terrain.iter_mut().zip(&grid.elevations_m) {
        let z = effective_base_mm + (elev_m - min_elev) * mm_per_m * options.z_scale;
        max_terrain_z = max_terrain_z.max(z);
        *dst = z;
    }

    let insert_radius = (options.insert_width_mm * 0.5).max(step_x_mm.max(step_y_mm) * 0.75);
    let groove_radius = insert_radius + options.clearance_mm;
    let search_radius = groove_radius + step_x_mm.max(step_y_mm) * 2.0;

    let dist_sq = compute_route_distance_sq(
        grid.cols,
        grid.rows,
        step_x_mm,
        step_y_mm,
        route_local_m,
        mm_per_m,
        search_radius,
    );

    let mut f_insert = vec![1.0_f64; grid.cols * grid.rows];
    let mut f_groove = vec![1.0_f64; grid.cols * grid.rows];
    for r in 1..(grid.rows - 1) {
        for c in 1..(grid.cols - 1) {
            let i = r * grid.cols + c;
            let d = if dist_sq[i].is_finite() {
                dist_sq[i].sqrt()
            } else {
                search_radius + 10.0
            };
            f_insert[i] = d - insert_radius;
            f_groove[i] = d - groove_radius;
        }
    }

    if let Some(ref fp) = f_footprint {
        let excluded = shape::mark_footprint_excluded_corners(grid.cols, grid.rows, fp);
        for (i, &is_excl) in excluded.iter().enumerate() {
            if is_excl {
                f_insert[i] = f_insert[i].max(0.5);
                f_groove[i] = f_groove[i].max(0.5);
            }
        }
    }

    let bottom_text_depth_mm = options
        .label
        .depth_mm
        .min((groove_floor_mm - 0.8).max(0.4))
        .max(0.3);

    let bottom_label = build_bottom_label_field(
        grid.cols,
        grid.rows,
        width_mm,
        depth_mm,
        step_x_mm,
        step_y_mm,
        options,
        mount_type,
        &mount_plan,
        f_footprint.as_deref(),
    );

    Ok(InlayContext {
        cols: grid.cols,
        rows: grid.rows,
        mm_per_m,
        width_mm,
        depth_mm,
        step_x_mm,
        step_y_mm,
        min_elev,
        max_elev,
        max_terrain_z,
        effective_base_mm,
        groove_floor_mm,
        z_terrain,
        f_insert,
        f_groove,
        use_magnet,
        f_magnet: mount_plan.f_opening,
        f_keyhole_cavity: mount_plan.f_keyhole_cavity,
        magnet_depth_mm,
        keyhole_lip_z_mm: mount_plan.keyhole_lip_z_mm,
        mount_pockets_placed: mount_plan.pockets_placed,
        mount_pockets_requested: mount_plan.pockets_requested,
        requested_wall_above_mount_mm,
        base_auto_thickened,
        label_mount_overlap: bottom_label.mount_overlap,
        label_bottom_omitted: bottom_label.omitted,
        label_clipped_ratio: bottom_label.clipped_ratio,
        f_footprint,
        f_bottom_text: bottom_label.field,
        bottom_text_depth_mm,
        shape: options.shape,
        label: options.label.clone(),
    })
}

#[allow(clippy::too_many_arguments)]
fn compute_route_distance_sq(
    cols: usize,
    rows: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    route_local_m: &[[f64; 2]],
    mm_per_m: f64,
    half_width: f64,
) -> Vec<f64> {
    let mut min_dist_sq = vec![f64::INFINITY; cols * rows];

    for seg in route_local_m.windows(2) {
        let ax = seg[0][0] * mm_per_m;
        let ay = seg[0][1] * mm_per_m;
        let bx = seg[1][0] * mm_per_m;
        let by = seg[1][1] * mm_per_m;

        let c_start = ((ax.min(bx) - half_width) / step_x_mm).floor().max(0.0) as usize;
        let c_end =
            (((ax.max(bx) + half_width) / step_x_mm).ceil().max(0.0) as usize).min(cols - 1);
        let r_start = ((ay.min(by) - half_width) / step_y_mm).floor().max(0.0) as usize;
        let r_end =
            (((ay.max(by) + half_width) / step_y_mm).ceil().max(0.0) as usize).min(rows - 1);

        if c_start > c_end || r_start > r_end {
            continue;
        }

        let abx = bx - ax;
        let aby = by - ay;
        let ab_len_sq = abx * abx + aby * aby;

        for r in r_start..=r_end {
            let py = r as f64 * step_y_mm;
            let row_offset = r * cols;
            for c in c_start..=c_end {
                let px = c as f64 * step_x_mm;
                let t = if ab_len_sq > 1e-12 {
                    (((px - ax) * abx + (py - ay) * aby) / ab_len_sq).clamp(0.0, 1.0)
                } else {
                    0.0
                };
                let dx = px - (ax + t * abx);
                let dy = py - (ay + t * aby);
                let dist_sq = dx * dx + dy * dy;

                let cell = &mut min_dist_sq[row_offset + c];
                if dist_sq < *cell {
                    *cell = dist_sq;
                }
            }
        }
    }

    min_dist_sq
}
