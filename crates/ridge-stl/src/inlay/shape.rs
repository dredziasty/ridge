use crate::marching_squares::{FastEdgeMap, Point2D, edge_key, marching_squares_split};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BaseShape {
    #[default]
    Rectangle,
    RoundedRect,
    Circle,
    Hexagon,
}

pub(super) const SQRT3_HALF: f64 = 0.866_025_403_784_438_6;

/// Computes the 2D signed distance field of the solid footprint at each grid corner.
/// Negative = inside solid material; non-negative = cut away (outside outer shape or inside keychain hole).
pub(super) fn build_footprint_field(
    cols: usize,
    rows: usize,
    width_mm: f64,
    depth_mm: f64,
    step_x_mm: f64,
    step_y_mm: f64,
    shape: BaseShape,
    corner_radius_mm: f64,
    keychain_hole_enabled: bool,
    keychain_hole_diameter_mm: f64,
) -> Option<Vec<f64>> {
    if shape == BaseShape::Rectangle && !keychain_hole_enabled {
        return None;
    }

    let cx = width_mm * 0.5;
    let cy = depth_mm * 0.5;
    let cell = step_x_mm.max(step_y_mm);
    // Keep non-rectangular outer contour strictly inside grid boundary by ~1 cell
    let inset = cell * 1.1;

    let hx = (cx - inset).max(2.0);
    let hy = (cy - inset).max(2.0);
    let circle_r = hx.min(hy);
    let hex_apothem = circle_r * SQRT3_HALF;
    let corner_r = corner_radius_mm.min(hx * 0.92).min(hy * 0.92).max(0.5);

    // Top-center keychain hole placed cleanly inside the upper margin
    let hole_r = (keychain_hole_diameter_mm * 0.5).max(1.2);
    let top_edge_y = match shape {
        BaseShape::Rectangle => depth_mm,
        BaseShape::RoundedRect => cy + hy,
        BaseShape::Circle => cy + circle_r,
        BaseShape::Hexagon => cy + hex_apothem,
    };
    let hole_margin = (hole_r + 3.2).max(cell * 2.5);
    let hole_cx = cx;
    let hole_cy = (top_edge_y - hole_margin).max(cy + 2.0);
    let use_hole = keychain_hole_enabled && (top_edge_y - cy) > (hole_margin + 2.0);

    if shape == BaseShape::Rectangle && !use_hole {
        return None;
    }

    let mut field = vec![-1.0_f64; cols * rows];

    for r in 0..rows {
        let y = r as f64 * step_y_mm;
        let dy = (y - cy).abs();
        for c in 0..cols {
            let x = c as f64 * step_x_mm;
            let dx = (x - cx).abs();

            let outer_sdf = match shape {
                BaseShape::Rectangle => -10.0,
                BaseShape::RoundedRect => {
                    let qx = dx - (hx - corner_r);
                    let qy = dy - (hy - corner_r);
                    qx.max(0.0).hypot(qy.max(0.0)) + qx.max(qy).min(0.0) - corner_r
                }
                BaseShape::Circle => dx.hypot(dy) - circle_r,
                BaseShape::Hexagon => {
                    let p1 = dy - hex_apothem;
                    let p2 = (SQRT3_HALF * dx + 0.5 * dy) - hex_apothem;
                    p1.max(p2)
                }
            };

            let mut f = outer_sdf;
            if use_hole {
                let hole_sdf = (x - hole_cx).hypot(y - hole_cy) - hole_r;
                // Cut away where hole_sdf < 0 => -hole_sdf > 0
                f = f.max(-hole_sdf);
            }

            // Guarantee non-rectangular outer grid border is always strictly outside
            if shape != BaseShape::Rectangle && (r == 0 || r == rows - 1 || c == 0 || c == cols - 1)
            {
                f = f.max(cell);
            }

            field[r * cols + c] = f;
        }
    }

    Some(field)
}

/// Marks grid corners that belong to any cell intersecting the footprint boundary (`f_footprint >= 0`).
/// Keeping groove / insert / magnet fields positive on these corners guarantees that no cell
/// is simultaneously split by `f_footprint` and by `f_groove`/`f_magnet`, ensuring exact top/bottom
/// boundary vertex parity (100% watertight manifold).
pub(super) fn mark_footprint_excluded_corners(
    cols: usize,
    rows: usize,
    f_footprint: &[f64],
) -> Vec<bool> {
    let mut excluded = vec![false; cols * rows];
    for r in 0..(rows - 1) {
        for c in 0..(cols - 1) {
            let i0 = r * cols + c;
            let i1 = i0 + 1;
            let i2 = (r + 1) * cols + c + 1;
            let i3 = (r + 1) * cols + c;
            if f_footprint[i0] >= 0.0
                || f_footprint[i1] >= 0.0
                || f_footprint[i2] >= 0.0
                || f_footprint[i3] >= 0.0
            {
                excluded[i0] = true;
                excluded[i1] = true;
                excluded[i2] = true;
                excluded[i3] = true;
            }
        }
    }
    excluded
}

/// Evaluates a scalar grid field bilinearly at `(x_mm, y_mm)`.
#[inline]
pub(super) fn sample_bilinear_grid(
    cols: usize,
    rows: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    field: &[f64],
    x_mm: f64,
    y_mm: f64,
) -> f64 {
    let gx = (x_mm / step_x_mm).clamp(0.0, (cols - 1) as f64);
    let gy = (y_mm / step_y_mm).clamp(0.0, (rows - 1) as f64);
    let c0 = (gx.floor() as usize).min(cols - 2);
    let r0 = (gy.floor() as usize).min(rows - 2);
    let fx = gx - c0 as f64;
    let fy = gy - r0 as f64;

    let f00 = field[r0 * cols + c0];
    let f10 = field[r0 * cols + c0 + 1];
    let f01 = field[(r0 + 1) * cols + c0];
    let f11 = field[(r0 + 1) * cols + c0 + 1];

    let bot = f00 + (f10 - f00) * fx;
    let top = f01 + (f11 - f01) * fx;
    bot + (top - bot) * fy
}

/// Builds a watertight top/bottom split on a grid clipped to `f_footprint < 0`.
/// Because `f_feature` (e.g. `f_groove` or `f_magnet`) is guaranteed strictly positive on all
/// cells touched by `f_footprint >= 0`, every cell is split by at most ONE field:
/// - Interior feature cells -> split by `f_feature` via `marching_squares_split`
/// - Boundary footprint cells -> split by `f_footprint` via `marching_squares_split`
/// - Fully outside cells (`f_footprint >= 0` on all 4 corners) -> omitted completely
///
/// Crucially, boundary footprint cells use identical 2D coordinates on top and bottom,
/// so vertical perimeter & hole walls match bit-for-bit!
#[allow(clippy::type_complexity)]
pub(super) fn split_with_footprint(
    cols: usize,
    rows: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    z_values: &[f64],
    f_feature: &[f64],
    f_footprint: &[f64],
) -> (Vec<Point2D>, Vec<[u32; 3]>, Vec<(usize, [u32; 3])>) {
    // 1. Run standard marching squares on f_footprint (keeps only inside: f_footprint < 0)
    //    and on f_feature (keeps inside: f_feature < 0).
    let (fp_pts, fp_inside, _) =
        marching_squares_split(cols, rows, step_x_mm, step_y_mm, z_values, f_footprint, false);
    let (feat_pts, feat_inside, feat_outside) =
        marching_squares_split(cols, rows, step_x_mm, step_y_mm, z_values, f_feature, true);

    // Build unified vertex table with canonical bit-key deduplication so shared corners
    // between fp_pts and feat_pts merge to identical indices!
    let mut points: Vec<Point2D> = Vec::with_capacity(fp_pts.len() + 1024);
    let mut pt_map: FastEdgeMap<u32> =
        FastEdgeMap::with_capacity_and_hasher(fp_pts.len() + 1024, Default::default());

    let mut intern = |p: Point2D| -> u32 {
        let kx = if p.x == 0.0 { 0.0_f32 } else { p.x }.to_bits();
        let ky = if p.y == 0.0 { 0.0_f32 } else { p.y }.to_bits();
        let key = edge_key(kx, ky);
        if let Some(&id) = pt_map.get(&key) {
            return id;
        }
        let id = points.len() as u32;
        points.push(p);
        pt_map.insert(key, id);
        id
    };

    let cell_cols = cols - 1;
    let cell_rows = rows - 1;

    // Classify every cell:
    // - 0: completely outside footprint (skip)
    // - 1: strictly inside footprint (use feat_inside & feat_outside)
    // - 2: straddles footprint boundary (use fp_inside)
    let mut cell_kind = vec![0_u8; cell_cols * cell_rows];
    for r in 0..cell_rows {
        for c in 0..cell_cols {
            let i0 = r * cols + c;
            let i1 = i0 + 1;
            let i2 = (r + 1) * cols + c + 1;
            let i3 = (r + 1) * cols + c;
            let in_count = u8::from(f_footprint[i0] < 0.0)
                + u8::from(f_footprint[i1] < 0.0)
                + u8::from(f_footprint[i2] < 0.0)
                + u8::from(f_footprint[i3] < 0.0);
            cell_kind[r * cell_cols + c] = match in_count {
                0 => 0,
                4 => 1,
                _ => 2,
            };
        }
    }

    let mut inside_tris: Vec<[u32; 3]> = Vec::with_capacity(feat_inside.len());
    let mut outside_tris: Vec<(usize, [u32; 3])> = Vec::with_capacity(feat_outside.len());

    // Feature-inside triangles are strictly inside cell_kind == 1 by construction
    for &[a, b, c] in &feat_inside {
        let ia = intern(feat_pts[a as usize]);
        let ib = intern(feat_pts[b as usize]);
        let ic = intern(feat_pts[c as usize]);
        inside_tris.push([ia, ib, ic]);
    }

    // Feature-outside triangles for strictly-inside cells (cell_kind == 1)
    for &(cell_idx, [a, b, c]) in &feat_outside {
        if cell_kind[cell_idx] == 1 {
            let ia = intern(feat_pts[a as usize]);
            let ib = intern(feat_pts[b as usize]);
            let ic = intern(feat_pts[c as usize]);
            outside_tris.push((cell_idx, [ia, ib, ic]));
        }
    }

    // Boundary triangles from fp_inside for straddling cells (cell_kind == 2)
    for &[a, b, c] in &fp_inside {
        let pa = fp_pts[a as usize];
        let pb = fp_pts[b as usize];
        let pc = fp_pts[c as usize];
        let cx_pt = (pa.x + pb.x + pc.x) / 3.0;
        let cy_pt = (pa.y + pb.y + pc.y) / 3.0;
        let col = ((f64::from(cx_pt) / step_x_mm).floor() as usize).min(cell_cols - 1);
        let row = ((f64::from(cy_pt) / step_y_mm).floor() as usize).min(cell_rows - 1);
        let cell_idx = row * cell_cols + col;
        if cell_kind[cell_idx] == 2 {
            let ia = intern(pa);
            let ib = intern(pb);
            let ic = intern(pc);
            outside_tris.push((cell_idx, [ia, ib, ic]));
        }
    }

    (points, inside_tris, outside_tris)
}
