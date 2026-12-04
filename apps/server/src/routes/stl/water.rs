use super::projection::LocalProjection;
use serde_json::Value;

struct RasterGrid<'a> {
    proj: &'a LocalProjection,
    cols: usize,
    rows: usize,
    dx_m: f64,
    dy_m: f64,
    river_half_width_m: f64,
}

pub(super) fn rasterize_water_mask(
    geojsons: &[String],
    cell_cols: usize,
    cell_rows: usize,
    proj: &LocalProjection,
) -> Vec<u8> {
    let dx_m = proj.width_m / cell_cols as f64;
    let dy_m = proj.depth_m / cell_rows as f64;
    let ctx = RasterGrid {
        proj,
        cols: cell_cols,
        rows: cell_rows,
        dx_m,
        dy_m,
        river_half_width_m: (dx_m.max(dy_m) * 0.75).max(12.0),
    };

    let mut mask = vec![0_u8; cell_cols * cell_rows];
    for raw in geojsons {
        if let Ok(value) = serde_json::from_str::<Value>(raw) {
            rasterize_geometry(&value, &ctx, &mut mask);
        }
    }
    mask
}

fn rasterize_geometry(geom: &Value, ctx: &RasterGrid<'_>, mask: &mut [u8]) {
    let Some(kind) = geom.get("type").and_then(Value::as_str) else {
        return;
    };

    match kind {
        "Polygon" => {
            if let Some(rings) = geom.get("coordinates").and_then(Value::as_array) {
                rasterize_polygon(rings, ctx, mask);
            }
        }
        "MultiPolygon" => {
            if let Some(polys) = geom.get("coordinates").and_then(Value::as_array) {
                for poly in polys {
                    if let Some(rings) = poly.as_array() {
                        rasterize_polygon(rings, ctx, mask);
                    }
                }
            }
        }
        "LineString" => {
            if let Some(coords) = geom.get("coordinates").and_then(Value::as_array) {
                rasterize_linestring(coords, ctx, mask);
            }
        }
        "MultiLineString" => {
            if let Some(lines) = geom.get("coordinates").and_then(Value::as_array) {
                for line in lines {
                    if let Some(coords) = line.as_array() {
                        rasterize_linestring(coords, ctx, mask);
                    }
                }
            }
        }
        "GeometryCollection" => {
            if let Some(geoms) = geom.get("geometries").and_then(Value::as_array) {
                for g in geoms {
                    rasterize_geometry(g, ctx, mask);
                }
            }
        }
        _ => {}
    }
}

fn parse_coords(arr: &[Value], proj: &LocalProjection) -> Vec<[f64; 2]> {
    arr.iter()
        .filter_map(|pt| {
            let pair = pt.as_array()?;
            let lon = pair.first()?.as_f64()?;
            let lat = pair.get(1)?.as_f64()?;
            Some(proj.project(lon, lat))
        })
        .collect()
}

fn rasterize_polygon(rings_json: &[Value], ctx: &RasterGrid<'_>, mask: &mut [u8]) {
    let mut rings: Vec<Vec<[f64; 2]>> = rings_json
        .iter()
        .filter_map(|r| r.as_array().map(|a| parse_coords(a, ctx.proj)))
        .filter(|r| r.len() >= 3)
        .collect();

    if rings.is_empty() {
        return;
    }

    for ring in &mut rings {
        if ring.first() != ring.last() {
            ring.push(ring[0]);
        }
    }

    let outer = &rings[0];
    let holes = &rings[1..];

    let mut min_x = f64::INFINITY;
    let mut max_x = f64::NEG_INFINITY;
    let mut min_y = f64::INFINITY;
    let mut max_y = f64::NEG_INFINITY;
    for &[x, y] in outer {
        min_x = min_x.min(x);
        max_x = max_x.max(x);
        min_y = min_y.min(y);
        max_y = max_y.max(y);
    }

    let c_start = (min_x / ctx.dx_m).floor().max(0.0) as usize;
    let c_end = ((max_x / ctx.dx_m).ceil().max(0.0) as usize).min(ctx.cols.saturating_sub(1));
    let r_start = (min_y / ctx.dy_m).floor().max(0.0) as usize;
    let r_end = ((max_y / ctx.dy_m).ceil().max(0.0) as usize).min(ctx.rows.saturating_sub(1));

    if c_start > c_end || r_start > r_end {
        return;
    }

    for r in r_start..=r_end {
        let cy = (r as f64 + 0.5) * ctx.dy_m;
        let row_offset = r * ctx.cols;
        for c in c_start..=c_end {
            if mask[row_offset + c] != 0 {
                continue;
            }
            let cx = (c as f64 + 0.5) * ctx.dx_m;
            if point_in_ring(cx, cy, outer) && !holes.iter().any(|h| point_in_ring(cx, cy, h)) {
                mask[row_offset + c] = 1;
            }
        }
    }
}

fn rasterize_linestring(coords_json: &[Value], ctx: &RasterGrid<'_>, mask: &mut [u8]) {
    let pts = parse_coords(coords_json, ctx.proj);
    if pts.len() < 2 {
        return;
    }
    let half_w = ctx.river_half_width_m;
    let half_w_sq = half_w * half_w;

    for seg in pts.windows(2) {
        let [ax, ay] = seg[0];
        let [bx, by] = seg[1];

        let c_start = ((ax.min(bx) - half_w) / ctx.dx_m).floor().max(0.0) as usize;
        let c_end = (((ax.max(bx) + half_w) / ctx.dx_m).ceil().max(0.0) as usize)
            .min(ctx.cols.saturating_sub(1));
        let r_start = ((ay.min(by) - half_w) / ctx.dy_m).floor().max(0.0) as usize;
        let r_end = (((ay.max(by) + half_w) / ctx.dy_m).ceil().max(0.0) as usize)
            .min(ctx.rows.saturating_sub(1));

        if c_start > c_end || r_start > r_end {
            continue;
        }

        let abx = bx - ax;
        let aby = by - ay;
        let ab_len_sq = abx * abx + aby * aby;

        for r in r_start..=r_end {
            let cy = (r as f64 + 0.5) * ctx.dy_m;
            let row_offset = r * ctx.cols;
            for c in c_start..=c_end {
                if mask[row_offset + c] != 0 {
                    continue;
                }
                let cx = (c as f64 + 0.5) * ctx.dx_m;
                let t = if ab_len_sq > 1e-12 {
                    (((cx - ax) * abx + (cy - ay) * aby) / ab_len_sq).clamp(0.0, 1.0)
                } else {
                    0.0
                };
                let dx = cx - (ax + t * abx);
                let dy = cy - (ay + t * aby);
                if dx * dx + dy * dy <= half_w_sq {
                    mask[row_offset + c] = 1;
                }
            }
        }
    }
}

fn point_in_ring(px: f64, py: f64, ring: &[[f64; 2]]) -> bool {
    let mut inside = false;
    for pair in ring.windows(2) {
        let [x1, y1] = pair[0];
        let [x2, y2] = pair[1];
        if ((y1 > py) != (y2 > py)) && (px < (x2 - x1) * (py - y1) / (y2 - y1) + x1) {
            inside = !inside;
        }
    }
    inside
}
