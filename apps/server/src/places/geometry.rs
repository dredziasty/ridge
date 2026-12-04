use super::{dto::RouteProfilePlaceDto, repo::PlaceCandidateRow};
use ridge_core::routing::engine::haversine_m;
use uuid::Uuid;

pub const METERS_PER_DEG_LAT: f64 = 111_319.490_793_273_58;

#[derive(Debug, Clone)]
struct ProjectedCandidate {
    id: Uuid,
    name: String,
    kind: String,
    elevation_m: Option<i32>,
    lon: f64,
    lat: f64,
    importance: i16,
    route_distance_m: f64,
    distance_to_route_m: f64,
}

pub fn match_and_deduplicate_places(
    coords: &[[f32; 2]],
    candidates: Vec<PlaceCandidateRow>,
    radius_m: f64,
    limit: usize,
) -> Vec<RouteProfilePlaceDto> {
    if coords.len() < 2 || candidates.is_empty() {
        return Vec::new();
    }

    let mut cum_dist = Vec::with_capacity(coords.len());
    cum_dist.push(0.0_f64);
    for pair in coords.windows(2) {
        let seg = f64::from(haversine_m(pair[0], pair[1]));
        cum_dist.push(cum_dist.last().copied().unwrap_or(0.0) + seg);
    }
    let total_route_m = *cum_dist.last().unwrap_or(&0.0);
    if total_route_m <= 1.0 {
        return Vec::new();
    }

    let center_lon = f64::from(coords[0][0]);
    let center_lat = f64::from(coords[0][1]);
    let meters_per_deg_lon = METERS_PER_DEG_LAT * center_lat.to_radians().cos().abs().max(1e-6);

    let local_pts: Vec<[f64; 2]> = coords
        .iter()
        .map(|&[lon, lat]| {
            [
                (f64::from(lon) - center_lon) * meters_per_deg_lon,
                (f64::from(lat) - center_lat) * METERS_PER_DEG_LAT,
            ]
        })
        .collect();

    let mut matched: Vec<ProjectedCandidate> = candidates
        .into_iter()
        .filter_map(|row| {
            let pt = [
                (row.lon - center_lon) * meters_per_deg_lon,
                (row.lat - center_lat) * METERS_PER_DEG_LAT,
            ];
            let (dist_m, route_dist_m) = project_point_onto_polyline(pt, &local_pts, &cum_dist)?;
            if dist_m <= radius_m {
                Some(ProjectedCandidate {
                    id: row.id,
                    name: row.name,
                    kind: row.kind,
                    elevation_m: row.elevation_m,
                    lon: row.lon,
                    lat: row.lat,
                    importance: row.importance,
                    route_distance_m: route_dist_m,
                    distance_to_route_m: dist_m,
                })
            } else {
                None
            }
        })
        .collect();

    // Sort by importance / kind / elevation so greedy deduplication preserves top landmarks
    matched.sort_by(|a, b| {
        let kind_bonus = |k: &str| -> i32 {
            match k {
                "hut" => 12,
                "peak" => 10,
                "saddle" => 4,
                _ => 0,
            }
        };
        let score_a = i32::from(a.importance) + kind_bonus(&a.kind);
        let score_b = i32::from(b.importance) + kind_bonus(&b.kind);
        score_b
            .cmp(&score_a)
            .then_with(|| b.elevation_m.unwrap_or(-1).cmp(&a.elevation_m.unwrap_or(-1)))
            .then_with(|| {
                a.distance_to_route_m
                    .partial_cmp(&b.distance_to_route_m)
                    .unwrap_or(std::cmp::Ordering::Equal)
            })
            .then_with(|| a.name.cmp(&b.name))
    });

    let min_same_gap_m = (total_route_m * 0.035).clamp(220.0, 900.0);
    let min_diff_kind_gap_m = 110.0;

    let mut selected: Vec<RouteProfilePlaceDto> = Vec::with_capacity(limit.min(matched.len()));
    for cand in matched {
        if selected.len() >= limit {
            break;
        }
        let too_close = selected.iter().any(|existing| {
            let gap = (existing.route_distance_m - cand.route_distance_m).abs();
            let threshold = if existing.kind == cand.kind {
                min_same_gap_m
            } else {
                min_diff_kind_gap_m
            };
            gap < threshold
        });
        if too_close {
            continue;
        }
        let rank = selected.len();
        selected.push(RouteProfilePlaceDto {
            id: cand.id.to_string(),
            name: cand.name,
            kind: cand.kind,
            elevation_m: cand.elevation_m,
            lon: cand.lon,
            lat: cand.lat,
            route_distance_m: cand.route_distance_m.round(),
            distance_to_route_m: cand.distance_to_route_m.round(),
            importance: cand.importance,
            priority_rank: rank,
        });
    }

    selected.sort_by(|a, b| {
        a.route_distance_m
            .partial_cmp(&b.route_distance_m)
            .unwrap_or(std::cmp::Ordering::Equal)
    });

    selected
}

pub fn project_point_onto_polyline(
    pt: [f64; 2],
    polyline: &[[f64; 2]],
    cum_dist: &[f64],
) -> Option<(f64, f64)> {
    if polyline.len() < 2 || polyline.len() != cum_dist.len() {
        return None;
    }

    let mut min_sq = f64::INFINITY;
    let mut best_route_m = 0.0;

    for i in 0..(polyline.len() - 1) {
        let ax = polyline[i][0];
        let ay = polyline[i][1];
        let bx = polyline[i + 1][0];
        let by = polyline[i + 1][1];
        let abx = bx - ax;
        let aby = by - ay;
        let ab_len_sq = abx * abx + aby * aby;
        let t = if ab_len_sq > 1e-12 {
            (((pt[0] - ax) * abx + (pt[1] - ay) * aby) / ab_len_sq).clamp(0.0, 1.0)
        } else {
            0.0
        };
        let dx = pt[0] - (ax + t * abx);
        let dy = pt[1] - (ay + t * aby);
        let d_sq = dx * dx + dy * dy;
        if d_sq < min_sq {
            min_sq = d_sq;
            let seg_len = cum_dist[i + 1] - cum_dist[i];
            best_route_m = cum_dist[i] + t * seg_len;
        }
    }

    if min_sq.is_finite() {
        Some((min_sq.sqrt(), best_route_m))
    } else {
        None
    }
}

pub fn point_to_polyline_dist_m(pt: [f64; 2], polyline: &[[f64; 2]]) -> f64 {
    let mut min_sq = f64::INFINITY;
    for seg in polyline.windows(2) {
        let ax = seg[0][0];
        let ay = seg[0][1];
        let bx = seg[1][0];
        let by = seg[1][1];
        let abx = bx - ax;
        let aby = by - ay;
        let ab_len_sq = abx * abx + aby * aby;
        let t = if ab_len_sq > 1e-12 {
            (((pt[0] - ax) * abx + (pt[1] - ay) * aby) / ab_len_sq).clamp(0.0, 1.0)
        } else {
            0.0
        };
        let dx = pt[0] - (ax + t * abx);
        let dy = pt[1] - (ay + t * aby);
        let d_sq = dx * dx + dy * dy;
        if d_sq < min_sq {
            min_sq = d_sq;
        }
    }
    if min_sq.is_finite() {
        min_sq.sqrt()
    } else {
        f64::INFINITY
    }
}
