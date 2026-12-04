use super::shape::{self, BaseShape, SQRT3_HALF, sample_bilinear_grid};
use serde::{Deserialize, Serialize};

const MAGNET_RADIAL_CLEARANCE_MM: f64 = 0.15;

pub(crate) const KEYHOLE_LIP_Z_MM: f64 = 1.6;
pub(crate) const KEYHOLE_CAVITY_Z_MM: f64 = 4.0;
pub(crate) const KEYHOLE_ENTRY_RADIUS_MM: f64 = 4.5;
pub(crate) const KEYHOLE_SLOT_HALF_WIDTH_MM: f64 = 2.3;
pub(crate) const KEYHOLE_SLOT_LENGTH_MM: f64 = 7.5;
pub(crate) const KEYHOLE_CAVITY_HALF_WIDTH_MM: f64 = 5.2;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MountType {
    None,
    #[default]
    MagnetCenter,
    MagnetDual,
    MagnetQuad,
    Keyhole,
}

impl MountType {
    pub fn is_magnet(self) -> bool {
        matches!(
            self,
            Self::MagnetCenter | Self::MagnetDual | Self::MagnetQuad
        )
    }

    pub fn requested_pocket_count(self) -> u8 {
        match self {
            Self::None => 0,
            Self::MagnetCenter | Self::Keyhole => 1,
            Self::MagnetDual => 2,
            Self::MagnetQuad => 4,
        }
    }
}

pub(crate) struct MountPlan {
    pub active: bool,
    /// Primary bottom opening SDF (`< 0` inside recess opening at `z = 0`).
    /// For magnet mounts this is the union of all magnet pockets; for `Keyhole` this is the lower opening.
    pub f_opening: Vec<f64>,
    /// Optional wider upper cavity SDF for stepped `Keyhole` undercut (`z = lip_z..cavity_z`).
    /// Guaranteed to strictly enclose `f_opening < 0` with zero shared split cells.
    pub f_keyhole_cavity: Option<Vec<f64>>,
    /// Depth of the mount recess from `z = 0` (`magnet_depth_mm` or `KEYHOLE_CAVITY_Z_MM`, or `0.0`).
    pub recess_depth_mm: f64,
    /// Height of the overhang lip for `Keyhole` (`KEYHOLE_LIP_Z_MM` when keyhole active, else `0.0`).
    pub keyhole_lip_z_mm: f64,
    /// Effective bounding box `[min_y, max_y]` occupied by mount recesses (used for bottom label placement).
    pub occupied_y_bounds: Option<(f64, f64)>,
    /// Number of pockets actually placed inside the footprint vs requested.
    pub pockets_placed: u8,
    pub pockets_requested: u8,
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn plan_mount_geometry(
    cols: usize,
    rows: usize,
    width_mm: f64,
    depth_mm: f64,
    step_x_mm: f64,
    step_y_mm: f64,
    shape_kind: BaseShape,
    corner_radius_mm: f64,
    keychain_hole_enabled: bool,
    keychain_hole_diameter_mm: f64,
    mount_type: MountType,
    magnet_diameter_mm: f64,
    magnet_depth_mm: f64,
    f_footprint: Option<&[f64]>,
) -> MountPlan {
    let total = cols * rows;
    let cell = step_x_mm.max(step_y_mm);
    let requested = mount_type.requested_pocket_count();

    if mount_type == MountType::None {
        return MountPlan {
            active: false,
            f_opening: vec![1.0_f64; total],
            f_keyhole_cavity: None,
            recess_depth_mm: 0.0,
            keyhole_lip_z_mm: 0.0,
            occupied_y_bounds: None,
            pockets_placed: 0,
            pockets_requested: 0,
        };
    }

    let cx = width_mm * 0.5;
    let cy = depth_mm * 0.5;
    let excluded = f_footprint.map(|fp| shape::mark_footprint_excluded_corners(cols, rows, fp));

    let footprint_clearance_at = |px: f64, py: f64| -> f64 {
        let wall_margin = px.min(width_mm - px).min(py).min(depth_mm - py);
        if let Some(fp) = f_footprint {
            let sdf = sample_bilinear_grid(cols, rows, step_x_mm, step_y_mm, fp, px, py);
            // Inside solid means sdf < 0, so positive distance to boundary is -sdf
            (-sdf).min(wall_margin)
        } else {
            wall_margin
        }
    };

    if mount_type == MountType::Keyhole {
        return build_keyhole_plan(
            cols,
            rows,
            width_mm,
            depth_mm,
            step_x_mm,
            step_y_mm,
            cell,
            shape_kind,
            keychain_hole_enabled,
            keychain_hole_diameter_mm,
            excluded.as_deref(),
            footprint_clearance_at,
        );
    }

    // Magnet mounts: Center / Dual / Quad
    let max_single_r = (width_mm.min(depth_mm) * 0.5 - cell * 2.5).max(0.0);
    let radius = (magnet_diameter_mm * 0.5 + MAGNET_RADIAL_CLEARANCE_MM).min(max_single_r);
    if radius < 2.0 {
        return MountPlan {
            active: false,
            f_opening: vec![1.0_f64; total],
            f_keyhole_cavity: None,
            recess_depth_mm: 0.0,
            keyhole_lip_z_mm: 0.0,
            occupied_y_bounds: None,
            pockets_placed: 0,
            pockets_requested: requested,
        };
    }

    let safe_edge_pad = radius + (cell * 2.2).max(2.6);
    let min_center_sep = radius * 2.0 + (cell * 2.5).max(3.0);

    let candidates: Vec<[f64; 2]> = match mount_type {
        MountType::MagnetCenter => vec![[cx, cy]],
        MountType::MagnetDual => {
            let horiz = width_mm >= depth_mm;
            let half_span = if horiz { cx } else { cy };
            let target_off = (half_span * 0.54)
                .min(half_span - safe_edge_pad - 1.5)
                .max(min_center_sep * 0.5);
            if target_off * 2.0 >= min_center_sep && target_off + safe_edge_pad <= half_span {
                if horiz {
                    vec![[cx - target_off, cy], [cx + target_off, cy]]
                } else {
                    vec![[cx, cy - target_off], [cx, cy + target_off]]
                }
            } else {
                vec![[cx, cy]]
            }
        }
        MountType::MagnetQuad => {
            let (dx, dy) = match shape_kind {
                BaseShape::Circle => {
                    let r_in = cx.min(cy) - safe_edge_pad - 1.5;
                    let d = (r_in * 0.62 * std::f64::consts::FRAC_1_SQRT_2).max(0.0);
                    (d, d)
                }
                BaseShape::Hexagon => {
                    let apothem = cx.min(cy) * SQRT3_HALF - safe_edge_pad - 1.5;
                    let d = (apothem * 0.64 * std::f64::consts::FRAC_1_SQRT_2).max(0.0);
                    (d, d)
                }
                BaseShape::RoundedRect => {
                    let corner_inset = corner_radius_mm * 0.45;
                    let dx = (cx - safe_edge_pad - corner_inset.max(2.0)).max(0.0) * 0.82;
                    let dy = (cy - safe_edge_pad - corner_inset.max(2.0)).max(0.0) * 0.82;
                    (dx, dy)
                }
                BaseShape::Rectangle => {
                    let dx = (cx - safe_edge_pad - 2.5).max(0.0) * 0.80;
                    let dy = (cy - safe_edge_pad - 2.5).max(0.0) * 0.80;
                    (dx, dy)
                }
            };
            if dx * 2.0 >= min_center_sep && dy * 2.0 >= min_center_sep {
                vec![
                    [cx - dx, cy - dy],
                    [cx + dx, cy - dy],
                    [cx - dx, cy + dy],
                    [cx + dx, cy + dy],
                ]
            } else if (cx - safe_edge_pad - 1.5) * 2.0 >= min_center_sep {
                let off = (cx * 0.54).min(cx - safe_edge_pad - 1.5);
                vec![[cx - off, cy], [cx + off, cy]]
            } else {
                vec![[cx, cy]]
            }
        }
        MountType::None | MountType::Keyhole => unreachable!(),
    };

    // Keep only centers safely inside the solid footprint (and away from keychain hole)
    let mut placed: Vec<[f64; 2]> = Vec::with_capacity(candidates.len());
    for pt in candidates {
        if footprint_clearance_at(pt[0], pt[1]) >= safe_edge_pad {
            placed.push(pt);
        }
    }

    if placed.is_empty() {
        return MountPlan {
            active: false,
            f_opening: vec![1.0_f64; total],
            f_keyhole_cavity: None,
            recess_depth_mm: 0.0,
            keyhole_lip_z_mm: 0.0,
            occupied_y_bounds: None,
            pockets_placed: 0,
            pockets_requested: requested,
        };
    }

    let mut f_opening = vec![1.0_f64; total];
    for r in 1..(rows - 1) {
        let y = r as f64 * step_y_mm;
        for c in 1..(cols - 1) {
            let x = c as f64 * step_x_mm;
            let mut min_sdf = f64::INFINITY;
            for &[px, py] in &placed {
                let d = (x - px).hypot(y - py) - radius;
                if d < min_sdf {
                    min_sdf = d;
                }
            }
            f_opening[r * cols + c] = min_sdf;
        }
    }

    if let Some(excl) = excluded.as_deref() {
        for (val, &is_excl) in f_opening.iter_mut().zip(excl) {
            if is_excl {
                *val = val.max(0.5);
            }
        }
    }

    let mut min_y = f64::INFINITY;
    let mut max_y = f64::NEG_INFINITY;
    for &[_, py] in &placed {
        min_y = min_y.min(py - radius);
        max_y = max_y.max(py + radius);
    }

    let has_inside = f_opening.iter().any(|&v| v < 0.0);

    MountPlan {
        active: has_inside,
        f_opening,
        f_keyhole_cavity: None,
        recess_depth_mm: if has_inside { magnet_depth_mm } else { 0.0 },
        keyhole_lip_z_mm: 0.0,
        occupied_y_bounds: if has_inside {
            Some((min_y, max_y))
        } else {
            None
        },
        pockets_placed: if has_inside { placed.len() as u8 } else { 0 },
        pockets_requested: requested,
    }
}

#[allow(clippy::too_many_arguments)]
fn build_keyhole_plan<F>(
    cols: usize,
    rows: usize,
    width_mm: f64,
    depth_mm: f64,
    step_x_mm: f64,
    step_y_mm: f64,
    cell: f64,
    shape_kind: BaseShape,
    keychain_hole_enabled: bool,
    keychain_hole_diameter_mm: f64,
    excluded: Option<&[bool]>,
    footprint_clearance_at: F,
) -> MountPlan
where
    F: Fn(f64, f64) -> f64,
{
    let total = cols * rows;
    let cx = width_mm * 0.5;
    let cy = depth_mm * 0.5;

    // Keyhole sits in the upper half so the map hangs balanced upright.
    // Lower entry circle is at (cx, entry_y), upper slot extends to (cx, slot_top_y).
    let top_edge_y = match shape_kind {
        BaseShape::Rectangle | BaseShape::RoundedRect => depth_mm,
        BaseShape::Circle => cy + cx.min(cy),
        BaseShape::Hexagon => cy + cx.min(cy) * SQRT3_HALF,
    };

    let cavity_margin = (cell * 1.8).max(0.75);
    let cavity_r = (KEYHOLE_ENTRY_RADIUS_MM + cavity_margin).max(KEYHOLE_CAVITY_HALF_WIDTH_MM);
    let keychain_clearance = if keychain_hole_enabled {
        keychain_hole_diameter_mm + 9.0
    } else {
        0.0
    };
    let top_safe_pad = cavity_r + 3.5 + keychain_clearance;
    let slot_top_y = (top_edge_y - top_safe_pad).min(depth_mm * 0.82);
    let entry_y = (slot_top_y - KEYHOLE_SLOT_LENGTH_MM).max(cy - 3.0);
    let actual_slot_len = slot_top_y - entry_y;

    let min_clear_needed = cavity_r + (cell * 2.0).max(2.2);
    let fits = actual_slot_len >= 4.0
        && footprint_clearance_at(cx, entry_y) >= min_clear_needed
        && footprint_clearance_at(cx, slot_top_y) >= min_clear_needed;

    if !fits {
        return MountPlan {
            active: false,
            f_opening: vec![1.0_f64; total],
            f_keyhole_cavity: None,
            recess_depth_mm: 0.0,
            keyhole_lip_z_mm: 0.0,
            occupied_y_bounds: None,
            pockets_placed: 0,
            pockets_requested: 1,
        };
    }

    let mut f_cavity = vec![1.0_f64; total];
    let mut f_opening = vec![1.0_f64; total];

    for r in 1..(rows - 1) {
        let y = r as f64 * step_y_mm;
        for c in 1..(cols - 1) {
            let x = c as f64 * step_x_mm;
            let idx = r * cols + c;

            // Vertical capsule from (cx, entry_y) to (cx, slot_top_y)
            let clamped_y = y.clamp(entry_y, slot_top_y);
            let dist_seg = (x - cx).hypot(y - clamped_y);
            let dist_entry = (x - cx).hypot(y - entry_y);

            // Outer cavity: full wide capsule enclosing both entry circle and upper screw-head pocket
            f_cavity[idx] = dist_seg - cavity_r;

            // Bottom opening at z = 0: entry circle UNION narrow upper slot
            let open_circle = dist_entry - KEYHOLE_ENTRY_RADIUS_MM;
            let open_slot = dist_seg - KEYHOLE_SLOT_HALF_WIDTH_MM;
            f_opening[idx] = open_circle.min(open_slot);
        }
    }

    // Step 1: Exclude footprint boundary cells from outer cavity
    if let Some(excl) = excluded {
        for (val, &is_excl) in f_cavity.iter_mut().zip(excl) {
            if is_excl {
                *val = val.max(0.5);
            }
        }
    }

    // Step 2: Guarantee strict topological nesting: no cell may be split by both f_cavity and f_opening.
    // Any corner belonging to a cell where f_cavity >= 0 on any corner is forced outside f_opening.
    let mut cav_excl = vec![false; total];
    for r in 0..(rows - 1) {
        for c in 0..(cols - 1) {
            let i0 = r * cols + c;
            let i1 = i0 + 1;
            let i2 = (r + 1) * cols + c + 1;
            let i3 = (r + 1) * cols + c;
            if f_cavity[i0] >= 0.0
                || f_cavity[i1] >= 0.0
                || f_cavity[i2] >= 0.0
                || f_cavity[i3] >= 0.0
            {
                cav_excl[i0] = true;
                cav_excl[i1] = true;
                cav_excl[i2] = true;
                cav_excl[i3] = true;
            }
        }
    }
    for (val, &is_excl) in f_opening.iter_mut().zip(&cav_excl) {
        if is_excl {
            *val = val.max(0.5);
        }
    }

    let has_open = f_opening.iter().any(|&v| v < 0.0);
    let has_cav = f_cavity.iter().any(|&v| v < 0.0);
    let active = has_open && has_cav;

    MountPlan {
        active,
        f_opening: if active { f_opening } else { vec![1.0_f64; total] },
        f_keyhole_cavity: if active { Some(f_cavity) } else { None },
        recess_depth_mm: if active { KEYHOLE_CAVITY_Z_MM } else { 0.0 },
        keyhole_lip_z_mm: if active { KEYHOLE_LIP_Z_MM } else { 0.0 },
        occupied_y_bounds: if active {
            Some((entry_y - cavity_r, slot_top_y + cavity_r))
        } else {
            None
        },
        pockets_placed: u8::from(active),
        pockets_requested: 1,
    }
}
