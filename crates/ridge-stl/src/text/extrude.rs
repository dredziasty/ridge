use super::StrokeSegment;
use crate::{
    MaterialMesh,
    marching_squares::{FastEdgeSet, edge_key, marching_squares_split, unpack_edge},
};

/// Builds a unified, non-self-intersecting watertight 3D mesh for all text strokes
/// over the rectangle `[x0..x1] × [y0..y1]` between `z_bot` and `z_top` using high-resolution
/// marching squares (`~0.18 mm` grid step) on the analytic stroke SDF.
#[allow(clippy::too_many_arguments)]
pub(crate) fn append_extruded_strokes_in_box(
    mesh: &mut MaterialMesh,
    strokes: &[StrokeSegment],
    x0: f64,
    x1: f64,
    y0: f64,
    y1: f64,
    z_bot: f32,
    z_top: f32,
) {
    if strokes.is_empty() || x1 <= x0 || y1 <= y0 {
        return;
    }

    let width = x1 - x0;
    let height = y1 - y0;
    let target_step = 0.18_f64;
    let cols = ((width / target_step).ceil() as usize + 1).clamp(32, 480);
    let rows = ((height / target_step).ceil() as usize + 1).clamp(16, 140);
    let step_x = width / (cols - 1) as f64;
    let step_y = height / (rows - 1) as f64;

    let local_strokes: Vec<StrokeSegment> = strokes
        .iter()
        .map(|s| StrokeSegment {
            a: [s.a[0] - x0, s.a[1] - y0],
            b: [s.b[0] - x0, s.b[1] - y0],
            radius: s.radius,
        })
        .collect();

    let sdf = rasterize_strokes_sdf(cols, rows, step_x, step_y, &local_strokes);
    let zeros = vec![0.0_f64; cols * rows];
    let (pts, inside_tris, _) =
        marching_squares_split(cols, rows, step_x, step_y, &zeros, &sdf, false);

    if inside_tris.is_empty() {
        return;
    }

    let ox = x0 as f32;
    let oy = y0 as f32;
    let mut edges =
        FastEdgeSet::with_capacity_and_hasher(inside_tris.len() * 3, Default::default());

    for &[a, b, c] in &inside_tris {
        let pa = pts[a as usize];
        let pb = pts[b as usize];
        let pc = pts[c as usize];

        let ax = pa.x + ox;
        let ay = pa.y + oy;
        let bx = pb.x + ox;
        let by = pb.y + oy;
        let cx = pc.x + ox;
        let cy = pc.y + oy;

        mesh.push_tri([ax, ay, z_top], [bx, by, z_top], [cx, cy, z_top]);
        mesh.push_tri([ax, ay, z_bot], [cx, cy, z_bot], [bx, by, z_bot]);

        edges.insert(edge_key(a, b));
        edges.insert(edge_key(b, c));
        edges.insert(edge_key(c, a));
    }

    for &key in &edges {
        let (u, v) = unpack_edge(key);
        if edges.contains(&edge_key(v, u)) {
            continue;
        }
        let pu = pts[u as usize];
        let pv = pts[v as usize];
        let ux = pu.x + ox;
        let uy = pu.y + oy;
        let vx = pv.x + ox;
        let vy = pv.y + oy;

        mesh.push_tri([ux, uy, z_top], [ux, uy, z_bot], [vx, vy, z_bot]);
        mesh.push_tri([ux, uy, z_top], [vx, vy, z_bot], [vx, vy, z_top]);
    }
}

/// Evaluates the 2D signed distance field of the stroke set on the grid (negative inside letters).
pub(crate) fn rasterize_strokes_sdf(
    cols: usize,
    rows: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    strokes: &[StrokeSegment],
) -> Vec<f64> {
    let mut sdf = vec![10.0_f64; cols * rows];

    for seg in strokes {
        let [ax, ay] = seg.a;
        let [bx, by] = seg.b;
        let pad = seg.radius + step_x_mm.max(step_y_mm) * 2.0;

        let c_start = ((ax.min(bx) - pad) / step_x_mm).floor().max(1.0) as usize;
        let c_end =
            (((ax.max(bx) + pad) / step_x_mm).ceil().max(0.0) as usize).min(cols.saturating_sub(2));
        let r_start = ((ay.min(by) - pad) / step_y_mm).floor().max(1.0) as usize;
        let r_end =
            (((ay.max(by) + pad) / step_y_mm).ceil().max(0.0) as usize).min(rows.saturating_sub(2));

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
                let d = (px - (ax + t * abx)).hypot(py - (ay + t * aby)) - seg.radius;
                let cell = &mut sdf[row_offset + c];
                if d < *cell {
                    *cell = d;
                }
            }
        }
    }

    sdf
}
