use super::{
    bottom::append_bottom_with_magnet,
    context::InlayContext,
    plaque::{append_front_plaque_single, append_front_plaque_split},
    shape::split_with_footprint,
};
use crate::{
    MaterialMesh,
    marching_squares::{
        FastEdgeMap, FastEdgeSet, Point2D, edge_key, marching_squares_split, unpack_edge,
    },
};

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
enum BaseLevel {
    Groove = 0,
    Mid = 1,
    Top = 2,
}

pub(super) fn build_single_base_mesh(ctx: &InlayContext) -> (MaterialMesh, f64) {
    let mut mesh = MaterialMesh::default();
    let groove_z = ctx.groove_floor_mm as f32;

    let (top_pts, groove_tris, terrain_tris) = match ctx.f_footprint.as_deref() {
        Some(fp) => split_with_footprint(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &ctx.z_terrain,
            &ctx.f_groove,
            fp,
        ),
        None => marching_squares_split(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &ctx.z_terrain,
            &ctx.f_groove,
            true,
        ),
    };

    let mut terrain_edges = if ctx.f_footprint.is_some() {
        FastEdgeSet::with_capacity_and_hasher(terrain_tris.len() * 3, Default::default())
    } else {
        FastEdgeSet::default()
    };

    for &(_, [a, b, c]) in &terrain_tris {
        let (pa, pb, pc) = (
            top_pts[a as usize],
            top_pts[b as usize],
            top_pts[c as usize],
        );
        mesh.push_tri([pa.x, pa.y, pa.z], [pb.x, pb.y, pb.z], [pc.x, pc.y, pc.z]);
        if ctx.f_footprint.is_some() {
            terrain_edges.insert(edge_key(a, b));
            terrain_edges.insert(edge_key(b, c));
            terrain_edges.insert(edge_key(c, a));
        }
    }

    let mut groove_edges =
        FastEdgeSet::with_capacity_and_hasher(groove_tris.len() * 3, Default::default());
    for &[a, b, c] in &groove_tris {
        let (pa, pb, pc) = (
            top_pts[a as usize],
            top_pts[b as usize],
            top_pts[c as usize],
        );
        mesh.push_tri(
            [pa.x, pa.y, groove_z],
            [pb.x, pb.y, groove_z],
            [pc.x, pc.y, groove_z],
        );
        groove_edges.insert(edge_key(a, b));
        groove_edges.insert(edge_key(b, c));
        groove_edges.insert(edge_key(c, a));
    }

    for &key in &groove_edges {
        let (u, v) = unpack_edge(key);
        if groove_edges.contains(&edge_key(v, u)) {
            continue;
        }
        let (pu, pv) = (top_pts[u as usize], top_pts[v as usize]);
        mesh.push_tri(
            [pu.x, pu.y, pu.z],
            [pv.x, pv.y, pv.z],
            [pv.x, pv.y, groove_z],
        );
        mesh.push_tri(
            [pu.x, pu.y, pu.z],
            [pv.x, pv.y, groove_z],
            [pu.x, pu.y, groove_z],
        );
    }

    if ctx.f_footprint.is_some() {
        for &key in &terrain_edges {
            let (u, v) = unpack_edge(key);
            let rev = edge_key(v, u);
            if terrain_edges.contains(&rev) || groove_edges.contains(&rev) {
                continue;
            }
            let (pu, pv) = (top_pts[u as usize], top_pts[v as usize]);
            push_vertical_strip(&mut mesh, pu, pv, pu.z, pv.z, 0.0, 0.0);
        }
    } else {
        let cell_cols = ctx.cols - 1;
        let cell_rows = ctx.rows - 1;
        let perimeter_len = 2 * cell_cols + 2 * cell_rows;
        let mut ring_top = Vec::with_capacity(perimeter_len);
        let mut ring_bot = Vec::with_capacity(perimeter_len);

        let corner_tb = |c: usize, r: usize| -> ([f32; 3], [f32; 3]) {
            let x = (c as f64 * ctx.step_x_mm) as f32;
            let y = (r as f64 * ctx.step_y_mm) as f32;
            let z = ctx.z_terrain[r * ctx.cols + c] as f32;
            ([x, y, z], [x, y, 0.0])
        };
        for c in 0..cell_cols {
            let (t, b) = corner_tb(c, 0);
            ring_top.push(t);
            ring_bot.push(b);
        }
        for r in 0..cell_rows {
            let (t, b) = corner_tb(cell_cols, r);
            ring_top.push(t);
            ring_bot.push(b);
        }
        for c in (1..=cell_cols).rev() {
            let (t, b) = corner_tb(c, cell_rows);
            ring_top.push(t);
            ring_bot.push(b);
        }
        for r in (1..=cell_rows).rev() {
            let (t, b) = corner_tb(0, r);
            ring_top.push(t);
            ring_bot.push(b);
        }
        for i in 0..perimeter_len {
            let next = (i + 1) % perimeter_len;
            mesh.push_tri(ring_top[i], ring_bot[i], ring_bot[next]);
            mesh.push_tri(ring_top[i], ring_bot[next], ring_top[next]);
        }
    }

    append_bottom_with_magnet(&mut mesh, ctx);
    let plaque_ext = append_front_plaque_single(&mut mesh, ctx);
    (mesh, plaque_ext)
}

pub(super) fn build_multicolor_base_meshes(
    ctx: &InlayContext,
    color_depth_mm: f64,
    cell_mat: &[u8],
) -> ([MaterialMesh; 4], f64) {
    let mut parts: [MaterialMesh; 4] = std::array::from_fn(|_| MaterialMesh::default());
    let groove_z = ctx.groove_floor_mm as f32;

    let (top_pts, groove_tris, terrain_tris) = match ctx.f_footprint.as_deref() {
        Some(fp) => split_with_footprint(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &ctx.z_terrain,
            &ctx.f_groove,
            fp,
        ),
        None => marching_squares_split(
            ctx.cols,
            ctx.rows,
            ctx.step_x_mm,
            ctx.step_y_mm,
            &ctx.z_terrain,
            &ctx.f_groove,
            true,
        ),
    };

    let mid_z_of = |z_top: f32| -> f32 {
        let zt = f64::from(z_top);
        (zt - color_depth_mm)
            .max(ctx.groove_floor_mm + 0.3)
            .min(zt - 0.25) as f32
    };

    let mut shell_tris: [Vec<[u32; 3]>; 2] = [Vec::new(), Vec::new()];
    let mut edge_level = FastEdgeMap::<BaseLevel>::with_capacity_and_hasher(
        (terrain_tris.len() + groove_tris.len()) * 3,
        Default::default(),
    );

    for &(cell_idx, tri) in &terrain_tris {
        let mat = cell_mat[cell_idx];
        let [a, b, c] = tri;
        let (pa, pb, pc) = (
            top_pts[a as usize],
            top_pts[b as usize],
            top_pts[c as usize],
        );

        if mat == 1 || mat == 2 {
            let shell = &mut parts[mat as usize];
            shell.push_tri([pa.x, pa.y, pa.z], [pb.x, pb.y, pb.z], [pc.x, pc.y, pc.z]);
            let ma = [pa.x, pa.y, mid_z_of(pa.z)];
            let mb = [pb.x, pb.y, mid_z_of(pb.z)];
            let mc = [pc.x, pc.y, mid_z_of(pc.z)];
            shell.push_tri(ma, mc, mb);
            shell_tris[(mat - 1) as usize].push(tri);

            parts[0].push_tri(ma, mb, mc);
            edge_level.insert(edge_key(a, b), BaseLevel::Mid);
            edge_level.insert(edge_key(b, c), BaseLevel::Mid);
            edge_level.insert(edge_key(c, a), BaseLevel::Mid);
        } else {
            parts[0].push_tri([pa.x, pa.y, pa.z], [pb.x, pb.y, pb.z], [pc.x, pc.y, pc.z]);
            edge_level.insert(edge_key(a, b), BaseLevel::Top);
            edge_level.insert(edge_key(b, c), BaseLevel::Top);
            edge_level.insert(edge_key(c, a), BaseLevel::Top);
        }
    }

    for &[a, b, c] in &groove_tris {
        let (pa, pb, pc) = (
            top_pts[a as usize],
            top_pts[b as usize],
            top_pts[c as usize],
        );
        parts[0].push_tri(
            [pa.x, pa.y, groove_z],
            [pb.x, pb.y, groove_z],
            [pc.x, pc.y, groove_z],
        );
        edge_level.insert(edge_key(a, b), BaseLevel::Groove);
        edge_level.insert(edge_key(b, c), BaseLevel::Groove);
        edge_level.insert(edge_key(c, a), BaseLevel::Groove);
    }

    for (idx_shell, tris) in shell_tris.iter().enumerate() {
        let mut edges = FastEdgeSet::with_capacity_and_hasher(tris.len() * 3, Default::default());
        for &[a, b, c] in tris {
            edges.insert(edge_key(a, b));
            edges.insert(edge_key(b, c));
            edges.insert(edge_key(c, a));
        }
        let shell = &mut parts[idx_shell + 1];
        for &key in &edges {
            let (u, v) = unpack_edge(key);
            if edges.contains(&edge_key(v, u)) {
                continue;
            }
            let (pu, pv) = (top_pts[u as usize], top_pts[v as usize]);
            push_vertical_strip(shell, pu, pv, pu.z, pv.z, mid_z_of(pu.z), mid_z_of(pv.z));
        }
    }

    let terrain = &mut parts[0];
    for (&key, &lvl) in &edge_level {
        let (u, v) = unpack_edge(key);
        let (pu, pv) = (top_pts[u as usize], top_pts[v as usize]);
        let (mu, mv) = (mid_z_of(pu.z), mid_z_of(pv.z));

        match edge_level.get(&edge_key(v, u)).copied() {
            Some(other) if lvl > other => match (lvl, other) {
                (BaseLevel::Top, BaseLevel::Mid) => {
                    push_vertical_strip(terrain, pu, pv, pu.z, pv.z, mu, mv);
                }
                (BaseLevel::Mid, BaseLevel::Groove) => {
                    push_vertical_strip(terrain, pu, pv, mu, mv, groove_z, groove_z);
                }
                (BaseLevel::Top, BaseLevel::Groove) => {
                    push_vertical_strip(terrain, pu, pv, pu.z, pv.z, mu, mv);
                    push_vertical_strip(terrain, pu, pv, mu, mv, groove_z, groove_z);
                }
                _ => {}
            },
            None => match lvl {
                BaseLevel::Top => {
                    push_vertical_strip(terrain, pu, pv, pu.z, pv.z, mu, mv);
                    push_vertical_strip(terrain, pu, pv, mu, mv, 0.0, 0.0);
                }
                BaseLevel::Mid => push_vertical_strip(terrain, pu, pv, mu, mv, 0.0, 0.0),
                BaseLevel::Groove => {
                    push_vertical_strip(terrain, pu, pv, groove_z, groove_z, 0.0, 0.0);
                }
            },
            _ => {}
        }
    }

    append_bottom_with_magnet(terrain, ctx);
    let [terrain_part, _, _, label_part] = &mut parts;
    let plaque_ext = append_front_plaque_split(terrain_part, label_part, ctx);
    (parts, plaque_ext)
}

#[inline]
fn push_vertical_strip(
    mesh: &mut MaterialMesh,
    pu: Point2D,
    pv: Point2D,
    hi_u: f32,
    hi_v: f32,
    lo_u: f32,
    lo_v: f32,
) {
    let hu = [pu.x, pu.y, hi_u];
    let hv = [pv.x, pv.y, hi_v];
    let lu = [pu.x, pu.y, lo_u];
    let lv = [pv.x, pv.y, lo_v];
    mesh.push_tri(hu, lu, lv);
    mesh.push_tri(hu, lv, hv);
}
