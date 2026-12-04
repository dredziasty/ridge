use std::fmt::Write as _;

const THUMB_VIEWBOX: f64 = 44.0;
const THUMB_PADDING: f64 = 5.0;
const THUMB_MAX_POINTS: usize = 36;

fn format_svg_num(out: &mut String, value: f64) {
    let rounded = (value * 10.0).round() / 10.0;
    let clean = if rounded.abs() < 0.05 { 0.0 } else { rounded };
    if (clean - clean.round()).abs() < 1e-9 {
        let _ = write!(out, "{}", clean.round() as i32);
    } else {
        let _ = write!(out, "{clean:.1}");
    }
}

/// Builds a compact SVG path `d` attribute in `0..44 × 0..44` viewBox coordinates,
/// preserving geographic aspect ratio via `cos(mid_lat)`.
pub fn build_route_thumbnail_path(coords: &[[f32; 2]]) -> Option<String> {
    let valid: Vec<[f32; 2]> = coords
        .iter()
        .copied()
        .filter(|[lon, lat]| lon.is_finite() && lat.is_finite())
        .collect();
    if valid.len() < 2 {
        return None;
    }

    let mut min_lon = f64::INFINITY;
    let mut max_lon = f64::NEG_INFINITY;
    let mut min_lat = f64::INFINITY;
    let mut max_lat = f64::NEG_INFINITY;
    for &[lon_f, lat_f] in &valid {
        let lon = f64::from(lon_f);
        let lat = f64::from(lat_f);
        min_lon = min_lon.min(lon);
        max_lon = max_lon.max(lon);
        min_lat = min_lat.min(lat);
        max_lat = max_lat.max(lat);
    }

    let mid_lat = 0.5 * (min_lat + max_lat);
    let cos_lat = mid_lat.to_radians().cos().abs().max(1e-4);
    let span_x = (max_lon - min_lon) * cos_lat;
    let span_y = max_lat - min_lat;
    let span = span_x.max(span_y);

    if span < 1e-9 {
        let c = THUMB_VIEWBOX * 0.5;
        let mut out = String::with_capacity(16);
        out.push('M');
        format_svg_num(&mut out, c);
        out.push(' ');
        format_svg_num(&mut out, c);
        out.push('L');
        format_svg_num(&mut out, c);
        out.push(' ');
        format_svg_num(&mut out, c);
        return Some(out);
    }

    let drawable = THUMB_VIEWBOX - 2.0 * THUMB_PADDING;
    let geo_span = (max_lon - min_lon).max(max_lat - min_lat);
    let tolerance = (geo_span / drawable) * 0.65;
    let simplified = simplify_polyline_rdp(&valid, tolerance, THUMB_MAX_POINTS);

    let scale = drawable / span;
    let offset_x = THUMB_PADDING + (drawable - span_x * scale) * 0.5;
    let offset_y = THUMB_PADDING + (drawable - span_y * scale) * 0.5;

    let mut out = String::with_capacity(simplified.len() * 10);
    let mut prev_quantized: Option<(i32, i32)> = None;

    for (idx, &[lon_f, lat_f]) in simplified.iter().enumerate() {
        let px = offset_x + (f64::from(lon_f) - min_lon) * cos_lat * scale;
        let py = THUMB_VIEWBOX - (offset_y + (f64::from(lat_f) - min_lat) * scale);
        let q = ((px * 10.0).round() as i32, (py * 10.0).round() as i32);

        if idx > 0 && idx + 1 < simplified.len() && prev_quantized == Some(q) {
            continue;
        }
        prev_quantized = Some(q);

        out.push(if out.is_empty() { 'M' } else { 'L' });
        format_svg_num(&mut out, px);
        out.push(' ');
        format_svg_num(&mut out, py);
    }

    (!out.is_empty()).then_some(out)
}

pub fn simplify_polyline_rdp(
    coords: &[[f32; 2]],
    tolerance: f64,
    max_points: usize,
) -> Vec<[f32; 2]> {
    if coords.len() <= 2 {
        return coords.to_vec();
    }

    let tol_sq = tolerance * tolerance;
    let mut keep = vec![false; coords.len()];
    keep[0] = true;
    keep[coords.len() - 1] = true;

    let mut stack = vec![(0_usize, coords.len() - 1)];
    while let Some((start, end)) = stack.pop() {
        if end <= start + 1 {
            continue;
        }
        let ax = f64::from(coords[start][0]);
        let ay = f64::from(coords[start][1]);
        let bx = f64::from(coords[end][0]);
        let by = f64::from(coords[end][1]);
        let abx = bx - ax;
        let aby = by - ay;
        let ab_len_sq = abx * abx + aby * aby;

        let mut max_d_sq = -1.0_f64;
        let mut max_idx = start;

        for (i, &[px_f, py_f]) in coords.iter().enumerate().take(end).skip(start + 1) {
            let px = f64::from(px_f);
            let py = f64::from(py_f);
            let d_sq = if ab_len_sq > 1e-18 {
                let t = (((px - ax) * abx + (py - ay) * aby) / ab_len_sq).clamp(0.0, 1.0);
                let dx = px - (ax + t * abx);
                let dy = py - (ay + t * aby);
                dx * dx + dy * dy
            } else {
                let dx = px - ax;
                let dy = py - ay;
                dx * dx + dy * dy
            };
            if d_sq > max_d_sq {
                max_d_sq = d_sq;
                max_idx = i;
            }
        }

        if max_d_sq > tol_sq && max_idx > start && max_idx < end {
            keep[max_idx] = true;
            stack.push((start, max_idx));
            stack.push((max_idx, end));
        }
    }

    let mut out: Vec<[f32; 2]> = coords
        .iter()
        .zip(keep.iter())
        .filter_map(|(&pt, &k)| k.then_some(pt))
        .collect();

    if out.len() > max_points && max_points >= 2 {
        let step = (out.len() - 1) as f64 / (max_points - 1) as f64;
        out = (0..max_points)
            .map(|i| {
                let idx = ((i as f64) * step).round() as usize;
                out[idx.min(out.len() - 1)]
            })
            .collect();
    }

    out
}
