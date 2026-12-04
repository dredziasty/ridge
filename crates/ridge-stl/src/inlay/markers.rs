use super::{
    context::InlayContext,
    options::{InlayOptions, PeakMarkerStyle},
    shape::sample_bilinear_grid,
};
use crate::MaterialMesh;
use std::f64::consts::TAU;

/// Appends watertight 3D peak markers to `base_target` (for off-route peaks) or `insert_target`
/// (for peaks sitting directly on the route insert so they never block physical assembly).
/// Returns `(max_base_marker_z, max_insert_marker_z)`.
pub(crate) fn append_peak_markers(
    ctx: &InlayContext,
    options: &InlayOptions,
    base_target: &mut MaterialMesh,
    insert_target: &mut MaterialMesh,
) -> (f64, f64) {
    let cfg = &options.peak_markers;
    if !cfg.enabled || cfg.points_local_m.is_empty() {
        return (0.0, 0.0);
    }

    let radius = cfg.size_mm * 0.5;
    let height = cfg.height_mm;
    let margin = radius + 1.0;

    let mut max_base_z = 0.0_f64;
    let mut max_insert_z = 0.0_f64;

    for &[x_m, y_m] in &cfg.points_local_m {
        if !x_m.is_finite() || !y_m.is_finite() {
            continue;
        }
        let mut x = x_m * ctx.mm_per_m;
        let mut y = y_m * ctx.mm_per_m;
        if x < margin || x > ctx.width_mm - margin || y < margin || y > ctx.depth_mm - margin {
            continue;
        }

        if let Some(ref fp) = ctx.f_footprint
            && sample_bilinear(ctx, fp, x, y) > -(radius + 0.5)
        {
            continue;
        }

        let insert_sdf = sample_bilinear(ctx, &ctx.f_insert, x, y);
        let groove_sdf = sample_bilinear(ctx, &ctx.f_groove, x, y);

        if insert_sdf <= 0.35 {
            // Peak sits on the route -> attach marker cleanly on top of the route insert
            let z_terrain = sample_bilinear(ctx, &ctx.z_terrain, x, y);
            let z_surf = (z_terrain + options.protrude_mm - ctx.groove_floor_mm).max(0.8);
            let z_bot = (z_surf - 0.35).max(0.25);
            let z_top = z_surf + height;
            emit_marker_solid(insert_target, cfg.style, x, y, radius, z_bot, z_top);
            max_insert_z = max_insert_z.max(z_top);
            continue;
        }

        if groove_sdf < radius + 0.25 {
            // Peak sits on the groove lip -> nudge outward along f_groove gradient onto solid terrain
            let eps = ctx.step_x_mm.max(ctx.step_y_mm);
            let gx = sample_bilinear(ctx, &ctx.f_groove, (x + eps).min(ctx.width_mm), y)
                - sample_bilinear(ctx, &ctx.f_groove, (x - eps).max(0.0), y);
            let gy = sample_bilinear(ctx, &ctx.f_groove, x, (y + eps).min(ctx.depth_mm))
                - sample_bilinear(ctx, &ctx.f_groove, x, (y - eps).max(0.0));
            let glen = gx.hypot(gy);
            if glen < 1e-6 {
                continue;
            }
            let push = (radius + 0.45 - groove_sdf).max(0.0);
            x += (gx / glen) * push;
            y += (gy / glen) * push;
            if x < margin || x > ctx.width_mm - margin || y < margin || y > ctx.depth_mm - margin {
                continue;
            }
            if let Some(ref fp) = ctx.f_footprint
                && sample_bilinear(ctx, fp, x, y) > -(radius + 0.5)
            {
                continue;
            }
            if sample_bilinear(ctx, &ctx.f_groove, x, y) < radius + 0.1 {
                continue;
            }
        }

        let z_surf = sample_bilinear(ctx, &ctx.z_terrain, x, y);
        let z_bot = (z_surf - 0.6).max(ctx.groove_floor_mm + 0.25);
        let z_top = z_surf + height;
        emit_marker_solid(base_target, cfg.style, x, y, radius, z_bot, z_top);
        max_base_z = max_base_z.max(z_top);
    }

    (max_base_z, max_insert_z)
}

fn sample_bilinear(ctx: &InlayContext, field: &[f64], x_mm: f64, y_mm: f64) -> f64 {
    sample_bilinear_grid(
        ctx.cols,
        ctx.rows,
        ctx.step_x_mm,
        ctx.step_y_mm,
        field,
        x_mm,
        y_mm,
    )
}

fn emit_marker_solid(
    mesh: &mut MaterialMesh,
    style: PeakMarkerStyle,
    cx: f64,
    cy: f64,
    radius: f64,
    z_bot: f64,
    z_top: f64,
) {
    if z_top <= z_bot + 0.2 || radius <= 0.2 {
        return;
    }
    match style {
        PeakMarkerStyle::Cone => emit_cone(mesh, cx, cy, radius, z_bot, z_top),
        PeakMarkerStyle::Cross => emit_cross(mesh, cx, cy, radius, z_bot, z_top),
        PeakMarkerStyle::Pin => emit_pin(mesh, cx, cy, radius, z_bot, z_top),
    }
}

fn emit_cone(
    mesh: &mut MaterialMesh,
    cx: f64,
    cy: f64,
    radius: f64,
    z_bot: f64,
    z_top: f64,
) {
    const SIDES: usize = 8;
    let mut ring = [[0.0_f32; 3]; SIDES];
    for (i, pt) in ring.iter_mut().enumerate() {
        let a = (i as f64 / SIDES as f64) * TAU;
        *pt = [
            (cx + radius * a.cos()) as f32,
            (cy + radius * a.sin()) as f32,
            z_bot as f32,
        ];
    }
    let bot_center = [cx as f32, cy as f32, z_bot as f32];
    let apex = [cx as f32, cy as f32, z_top as f32];

    for i in 0..SIDES {
        let next = (i + 1) % SIDES;
        // Side face (outward normal)
        mesh.push_tri(ring[i], ring[next], apex);
        // Bottom cap (-Z normal)
        mesh.push_tri(bot_center, ring[next], ring[i]);
    }
}

/// Emits a watertight 12-vertex extruded `+` cross (zero self-intersections, 100% 2-manifold).
fn emit_cross(
    mesh: &mut MaterialMesh,
    cx: f64,
    cy: f64,
    radius: f64,
    z_bot: f64,
    z_top: f64,
) {
    let r = radius as f32;
    let w = (radius * 0.38).max(0.35) as f32;
    let x = cx as f32;
    let y = cy as f32;
    let zb = z_bot as f32;
    let zt = z_top as f32;

    // 12 CCW boundary vertices around the `+` polygon
    let poly: [[f32; 2]; 12] = [
        [x - w, y - r], // 0
        [x + w, y - r], // 1
        [x + w, y - w], // 2
        [x + r, y - w], // 3
        [x + r, y + w], // 4
        [x + w, y + w], // 5
        [x + w, y + r], // 6
        [x - w, y + r], // 7
        [x - w, y + w], // 8
        [x - r, y + w], // 9
        [x - r, y - w], // 10
        [x - w, y - w], // 11
    ];

    // Exact non-overlapping triangulation of the `+` (center square + 4 arms = 10 tris)
    const TRIS: [[usize; 3]; 10] = [
        // Center square (11, 2, 5, 8)
        [11, 2, 5],
        [11, 5, 8],
        // South arm (0, 1, 2, 11)
        [0, 1, 2],
        [0, 2, 11],
        // East arm (2, 3, 4, 5)
        [2, 3, 4],
        [2, 4, 5],
        // North arm (8, 5, 6, 7)
        [8, 5, 6],
        [8, 6, 7],
        // West arm (10, 11, 8, 9)
        [10, 11, 8],
        [10, 8, 9],
    ];

    for [a, b, c] in TRIS {
        let (pa, pb, pc) = (poly[a], poly[b], poly[c]);
        // Top (+Z)
        mesh.push_tri([pa[0], pa[1], zt], [pb[0], pb[1], zt], [pc[0], pc[1], zt]);
        // Bottom (-Z)
        mesh.push_tri([pa[0], pa[1], zb], [pc[0], pc[1], zb], [pb[0], pb[1], zb]);
    }

    for i in 0..12 {
        let next = (i + 1) % 12;
        let pu = poly[i];
        let pv = poly[next];
        mesh.push_tri([pu[0], pu[1], zt], [pu[0], pu[1], zb], [pv[0], pv[1], zb]);
        mesh.push_tri([pu[0], pu[1], zt], [pv[0], pv[1], zb], [pv[0], pv[1], zt]);
    }
}

/// Emits a support-free chamfered 8-sided summit pin (shaft -> 45° flare -> tapered head).
fn emit_pin(mesh: &mut MaterialMesh, cx: f64, cy: f64, radius: f64, z_bot: f64, z_top: f64) {
    const SIDES: usize = 8;
    let h = z_top - z_bot;
    let r_shaft = (radius * 0.52).max(0.45);
    let r_head = radius;
    let r_top = (radius * 0.42).max(0.35);

    let levels: [(f64, f64); 4] = [
        (z_bot, r_shaft),
        (z_bot + h * 0.40, r_shaft),
        (z_bot + h * 0.72, r_head),
        (z_top, r_top),
    ];

    let mut rings = [[[0.0_f32; 3]; SIDES]; 4];
    for (lvl, &(z, r)) in levels.iter().enumerate() {
        for i in 0..SIDES {
            let a = (i as f64 / SIDES as f64) * TAU;
            rings[lvl][i] = [
                (cx + r * a.cos()) as f32,
                (cy + r * a.sin()) as f32,
                z as f32,
            ];
        }
    }

    // Bottom cap (-Z)
    let bot_c = [cx as f32, cy as f32, z_bot as f32];
    for i in 0..SIDES {
        let next = (i + 1) % SIDES;
        mesh.push_tri(bot_c, rings[0][next], rings[0][i]);
    }

    // Side bands between consecutive rings
    for band in 0..3 {
        for i in 0..SIDES {
            let next = (i + 1) % SIDES;
            let lo0 = rings[band][i];
            let lo1 = rings[band][next];
            let hi0 = rings[band + 1][i];
            let hi1 = rings[band + 1][next];
            mesh.push_tri(lo0, lo1, hi1);
            mesh.push_tri(lo0, hi1, hi0);
        }
    }

    // Top cap (+Z)
    let top_c = [cx as f32, cy as f32, z_top as f32];
    for i in 0..SIDES {
        let next = (i + 1) % SIDES;
        mesh.push_tri(top_c, rings[3][i], rings[3][next]);
    }
}
