use super::context::InlayContext;
use crate::{
    MaterialMesh,
    marching_squares::{FastEdgeSet, edge_key, marching_squares_split, unpack_edge},
};

pub(super) fn build_insert_mesh(ctx: &InlayContext, protrude_mm: f64) -> (MaterialMesh, f64) {
    let (points, inside_tris, _) = marching_squares_split(
        ctx.cols,
        ctx.rows,
        ctx.step_x_mm,
        ctx.step_y_mm,
        &ctx.z_terrain,
        &ctx.f_insert,
        false,
    );

    let mut mesh = MaterialMesh::default();
    let mut max_insert_z = 0.0_f64;
    let mut edges =
        FastEdgeSet::with_capacity_and_hasher(inside_tris.len() * 3, Default::default());

    for &[a, b, c] in &inside_tris {
        let pa = points[a as usize];
        let pb = points[b as usize];
        let pc = points[c as usize];

        let za = (f64::from(pa.z) + protrude_mm - ctx.groove_floor_mm).max(0.8);
        let zb = (f64::from(pb.z) + protrude_mm - ctx.groove_floor_mm).max(0.8);
        let zc = (f64::from(pc.z) + protrude_mm - ctx.groove_floor_mm).max(0.8);
        max_insert_z = max_insert_z.max(za).max(zb).max(zc);

        mesh.push_tri(
            [pa.x, pa.y, za as f32],
            [pb.x, pb.y, zb as f32],
            [pc.x, pc.y, zc as f32],
        );
        mesh.push_tri([pa.x, pa.y, 0.0], [pc.x, pc.y, 0.0], [pb.x, pb.y, 0.0]);

        edges.insert(edge_key(a, b));
        edges.insert(edge_key(b, c));
        edges.insert(edge_key(c, a));
    }

    for &key in &edges {
        let (u, v) = unpack_edge(key);
        if edges.contains(&edge_key(v, u)) {
            continue;
        }
        let pu = points[u as usize];
        let pv = points[v as usize];
        let zu = (f64::from(pu.z) + protrude_mm - ctx.groove_floor_mm).max(0.8) as f32;
        let zv = (f64::from(pv.z) + protrude_mm - ctx.groove_floor_mm).max(0.8) as f32;

        mesh.push_tri([pu.x, pu.y, zu], [pu.x, pu.y, 0.0], [pv.x, pv.y, 0.0]);
        mesh.push_tri([pu.x, pu.y, zu], [pv.x, pv.y, 0.0], [pv.x, pv.y, zv]);
    }

    (mesh, max_insert_z)
}
