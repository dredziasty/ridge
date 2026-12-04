use super::{context::InlayContext, shape::split_with_footprint};
use crate::{
    MaterialMesh,
    marching_squares::{FastEdgeSet, Point2D, edge_key, marching_squares_split, unpack_edge},
};

pub(super) fn append_bottom_with_magnet(mesh: &mut MaterialMesh, ctx: &InlayContext) {
    let cell_cols = ctx.cols - 1;
    let cell_rows = ctx.rows - 1;

    if !ctx.use_magnet && ctx.f_footprint.is_none() && ctx.f_bottom_text.is_none() {
        let perimeter_len = 2 * cell_cols + 2 * cell_rows;
        let mut ring = Vec::with_capacity(perimeter_len);
        let corner = |c: usize, r: usize| -> [f32; 3] {
            [
                (c as f64 * ctx.step_x_mm) as f32,
                (r as f64 * ctx.step_y_mm) as f32,
                0.0,
            ]
        };
        for c in 0..cell_cols {
            ring.push(corner(c, 0));
        }
        for r in 0..cell_rows {
            ring.push(corner(cell_cols, r));
        }
        for c in (1..=cell_cols).rev() {
            ring.push(corner(c, cell_rows));
        }
        for r in (1..=cell_rows).rev() {
            ring.push(corner(0, r));
        }

        let center = [
            (ctx.width_mm * 0.5) as f32,
            (ctx.depth_mm * 0.5) as f32,
            0.0,
        ];
        for i in 0..perimeter_len {
            let next = (i + 1) % perimeter_len;
            mesh.push_tri(center, ring[next], ring[i]);
        }
        return;
    }

    let zeros = vec![0.0_f64; ctx.cols * ctx.rows];
    let (bot_pts, pocket_tris, flat_tris) = match ctx.f_footprint.as_deref() {
        Some(fp) => split_with_footprint(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &zeros,
            &ctx.f_magnet,
            fp,
        ),
        None => marching_squares_split(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &zeros,
            &ctx.f_magnet,
            true,
        ),
    };
    let pocket_z = ctx.magnet_depth_mm as f32;

    let mut text_cells = vec![false; cell_cols * cell_rows];
    if let Some(ref f_text) = ctx.f_bottom_text {
        for r in 0..cell_rows {
            for c in 0..cell_cols {
                let i0 = r * ctx.cols + c;
                let i1 = i0 + 1;
                let i2 = (r + 1) * ctx.cols + c + 1;
                let i3 = (r + 1) * ctx.cols + c;
                if f_text[i0] < 0.0 || f_text[i1] < 0.0 || f_text[i2] < 0.0 || f_text[i3] < 0.0 {
                    text_cells[r * cell_cols + c] = true;
                }
            }
        }
    }

    for &(cell_idx, [a, b, c]) in &flat_tris {
        if text_cells[cell_idx] {
            continue;
        }
        let (pa, pb, pc) = (
            bot_pts[a as usize],
            bot_pts[b as usize],
            bot_pts[c as usize],
        );
        mesh.push_tri([pa.x, pa.y, 0.0], [pc.x, pc.y, 0.0], [pb.x, pb.y, 0.0]);
    }

    if let Some(ref f_cavity) = ctx.f_keyhole_cavity {
        append_keyhole_recess(
            mesh,
            ctx,
            &zeros,
            &bot_pts,
            &pocket_tris,
            &flat_tris,
            f_cavity,
            ctx.keyhole_lip_z_mm as f32,
            pocket_z,
        );
    } else {
        append_bottom_recess(mesh, &bot_pts, &pocket_tris, pocket_z);
    }

    if let Some(ref f_text) = ctx.f_bottom_text {
        let (txt_pts, txt_in, txt_out) = marching_squares_split(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &zeros,
            f_text,
            true,
        );
        for &(cell_idx, [a, b, c]) in &txt_out {
            if !text_cells[cell_idx] {
                continue;
            }
            let (pa, pb, pc) = (
                txt_pts[a as usize],
                txt_pts[b as usize],
                txt_pts[c as usize],
            );
            mesh.push_tri([pa.x, pa.y, 0.0], [pc.x, pc.y, 0.0], [pb.x, pb.y, 0.0]);
        }
        append_bottom_recess(mesh, &txt_pts, &txt_in, ctx.bottom_text_depth_mm as f32);
    }
}

fn append_bottom_recess(
    mesh: &mut MaterialMesh,
    pts: &[Point2D],
    recess_tris: &[[u32; 3]],
    recess_z: f32,
) {
    if recess_tris.is_empty() {
        return;
    }

    let mut edges =
        FastEdgeSet::with_capacity_and_hasher(recess_tris.len() * 3, Default::default());
    for &[a, b, c] in recess_tris {
        let (pa, pb, pc) = (pts[a as usize], pts[b as usize], pts[c as usize]);
        mesh.push_tri(
            [pa.x, pa.y, recess_z],
            [pc.x, pc.y, recess_z],
            [pb.x, pb.y, recess_z],
        );
        edges.insert(edge_key(a, b));
        edges.insert(edge_key(b, c));
        edges.insert(edge_key(c, a));
    }

    for &key in &edges {
        let (u, v) = unpack_edge(key);
        if edges.contains(&edge_key(v, u)) {
            continue;
        }
        let (pu, pv) = (pts[u as usize], pts[v as usize]);
        mesh.push_tri(
            [pu.x, pu.y, recess_z],
            [pv.x, pv.y, recess_z],
            [pv.x, pv.y, 0.0],
        );
        mesh.push_tri([pu.x, pu.y, recess_z], [pv.x, pv.y, 0.0], [pu.x, pu.y, 0.0]);
    }
}

#[allow(clippy::too_many_arguments)]
fn append_keyhole_recess(
    mesh: &mut MaterialMesh,
    ctx: &InlayContext,
    zeros: &[f64],
    open_pts: &[Point2D],
    open_tris: &[[u32; 3]],
    flat_tris: &[(usize, [u32; 3])],
    f_cavity: &[f64],
    lip_z: f32,
    cavity_z: f32,
) {
    if open_tris.is_empty() {
        return;
    }

    let mut open_edges =
        FastEdgeSet::with_capacity_and_hasher(open_tris.len() * 3, Default::default());
    for &[a, b, c] in open_tris {
        open_edges.insert(edge_key(a, b));
        open_edges.insert(edge_key(b, c));
        open_edges.insert(edge_key(c, a));
    }
    for &key in &open_edges {
        let (u, v) = unpack_edge(key);
        if open_edges.contains(&edge_key(v, u)) {
            continue;
        }
        let (pu, pv) = (open_pts[u as usize], open_pts[v as usize]);
        mesh.push_tri([pu.x, pu.y, lip_z], [pv.x, pv.y, lip_z], [pv.x, pv.y, 0.0]);
        mesh.push_tri([pu.x, pu.y, lip_z], [pv.x, pv.y, 0.0], [pu.x, pu.y, 0.0]);
    }

    let cell_cols = ctx.cols - 1;
    let cell_rows = ctx.rows - 1;
    let mut cav_in_count = vec![0_u8; cell_cols * cell_rows];
    for r in 0..cell_rows {
        for c in 0..cell_cols {
            let i0 = r * ctx.cols + c;
            let i1 = i0 + 1;
            let i2 = (r + 1) * ctx.cols + c + 1;
            let i3 = (r + 1) * ctx.cols + c;
            cav_in_count[r * cell_cols + c] = u8::from(f_cavity[i0] < 0.0)
                + u8::from(f_cavity[i1] < 0.0)
                + u8::from(f_cavity[i2] < 0.0)
                + u8::from(f_cavity[i3] < 0.0);
        }
    }

    for &(cell_idx, [a, b, c]) in flat_tris {
        if cav_in_count[cell_idx] != 4 {
            continue;
        }
        let (pa, pb, pc) = (
            open_pts[a as usize],
            open_pts[b as usize],
            open_pts[c as usize],
        );
        mesh.push_tri(
            [pa.x, pa.y, lip_z],
            [pb.x, pb.y, lip_z],
            [pc.x, pc.y, lip_z],
        );
    }

    let (cav_pts, cav_inside, _) = marching_squares_split(
        ctx.cols,
        ctx.rows,
        ctx.step_x_mm,
        ctx.step_y_mm,
        zeros,
        f_cavity,
        false,
    );
    if cav_inside.is_empty() {
        return;
    }

    let mut cav_edges =
        FastEdgeSet::with_capacity_and_hasher(cav_inside.len() * 3, Default::default());
    for &[a, b, c] in &cav_inside {
        let (pa, pb, pc) = (
            cav_pts[a as usize],
            cav_pts[b as usize],
            cav_pts[c as usize],
        );

        mesh.push_tri(
            [pa.x, pa.y, cavity_z],
            [pc.x, pc.y, cavity_z],
            [pb.x, pb.y, cavity_z],
        );

        let cx_pt = (pa.x + pb.x + pc.x) / 3.0;
        let cy_pt = (pa.y + pb.y + pc.y) / 3.0;
        let col = ((f64::from(cx_pt) / ctx.step_x_mm).floor() as usize).min(cell_cols - 1);
        let row = ((f64::from(cy_pt) / ctx.step_y_mm).floor() as usize).min(cell_rows - 1);
        let count = cav_in_count[row * cell_cols + col];
        if (1..=3).contains(&count) {
            mesh.push_tri(
                [pa.x, pa.y, lip_z],
                [pb.x, pb.y, lip_z],
                [pc.x, pc.y, lip_z],
            );
        }

        cav_edges.insert(edge_key(a, b));
        cav_edges.insert(edge_key(b, c));
        cav_edges.insert(edge_key(c, a));
    }

    for &key in &cav_edges {
        let (u, v) = unpack_edge(key);
        if cav_edges.contains(&edge_key(v, u)) {
            continue;
        }
        let (pu, pv) = (cav_pts[u as usize], cav_pts[v as usize]);
        mesh.push_tri(
            [pu.x, pu.y, cavity_z],
            [pv.x, pv.y, cavity_z],
            [pv.x, pv.y, lip_z],
        );
        mesh.push_tri(
            [pu.x, pu.y, cavity_z],
            [pv.x, pv.y, lip_z],
            [pu.x, pu.y, lip_z],
        );
    }
}
