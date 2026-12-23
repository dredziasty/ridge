use osmpbf::{Element, ElementReader, RelMemberType};
use ridge_core::routing::RoutingEngine;
use ridge_tools::places::classify::classify_element;
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};
use std::io::Read;

struct RouteInput {
    slug: String,
    waypoints: Vec<[f32; 2]>,
}

struct RoutedSpec {
    slug: String,
    coordinates: Vec<[f32; 2]>,
    distance_km: f64,
    bbox: [f64; 4],
}

struct WayPlaceCandidate {
    id: String,
    name: String,
    kind: &'static str,
    elevation_m: Option<i32>,
    importance: i16,
    refs: Vec<i64>,
}

fn is_water_area_tags<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> bool {
    let mut water = false;
    for (k, v) in tags {
        match (k, v) {
            ("natural", "water") | ("landuse", "reservoir") | ("waterway", "riverbank") => {
                water = true;
            }
            ("intermittent", "yes") | ("seasonal", "yes") => return false,
            _ => {}
        }
    }
    water
}

fn compute_padded_bbox(coords: &[[f32; 2]], pad_deg: f64) -> [f64; 4] {
    let mut min_lon = f64::INFINITY;
    let mut max_lon = f64::NEG_INFINITY;
    let mut min_lat = f64::INFINITY;
    let mut max_lat = f64::NEG_INFINITY;
    for &[lon, lat] in coords {
        min_lon = min_lon.min(f64::from(lon));
        max_lon = max_lon.max(f64::from(lon));
        min_lat = min_lat.min(f64::from(lat));
        max_lat = max_lat.max(f64::from(lat));
    }
    let span = (max_lon - min_lon).max(max_lat - min_lat).max(0.02);
    let margin = (span * 0.95).max(pad_deg);
    [
        min_lon - margin,
        min_lat - margin,
        max_lon + margin,
        max_lat + margin,
    ]
}

fn in_bbox(lon: f64, lat: f64, bbox: &[f64; 4]) -> bool {
    lon >= bbox[0] && lon <= bbox[2] && lat >= bbox[1] && lat <= bbox[3]
}

fn stitch_rings(way_ids: &[i64], ways: &HashMap<i64, Vec<i64>>) -> Vec<Vec<i64>> {
    let mut rings = Vec::new();
    let mut open: Vec<Vec<i64>> = Vec::new();
    for &wid in way_ids {
        let Some(refs) = ways.get(&wid) else {
            continue;
        };
        if refs.len() < 2 {
            continue;
        }
        if refs.len() >= 4 && refs.first() == refs.last() {
            rings.push(refs.clone());
        } else {
            open.push(refs.clone());
        }
    }
    while let Some(mut cur) = open.pop() {
        loop {
            let (Some(&start), Some(&end)) = (cur.first(), cur.last()) else {
                break;
            };
            if cur.len() >= 4 && start == end {
                rings.push(cur);
                break;
            }
            let Some(idx) = open
                .iter()
                .position(|s| s.first() == Some(&end) || s.last() == Some(&end))
            else {
                break;
            };
            let mut seg = open.swap_remove(idx);
            if seg.last() == Some(&end) {
                seg.reverse();
            }
            cur.extend_from_slice(&seg[1..]);
        }
    }
    rings
}

fn resolve_ring(refs: &[i64], nodes: &HashMap<i64, [f64; 2]>) -> Option<Vec<[f64; 2]>> {
    let mut ring = Vec::with_capacity(refs.len());
    for nid in refs {
        ring.push(*nodes.get(nid)?);
    }
    if ring.len() < 4 {
        return None;
    }
    if ring.first() != ring.last() {
        ring.push(ring[0]);
    }
    Some(ring)
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let graph_path = args
        .next()
        .unwrap_or_else(|| "data/poland-trails.bin".to_string());
    let pbf_path = args
        .next()
        .unwrap_or_else(|| "data/poland-border.osm.pbf".to_string());

    let mut stdin_buf = String::new();
    std::io::stdin().read_to_string(&mut stdin_buf)?;
    let raw: Value = serde_json::from_str(&stdin_buf)?;
    let specs_arr = raw
        .as_array()
        .ok_or("Expected JSON array of {slug, waypoints} on stdin")?;

    let mut inputs = Vec::with_capacity(specs_arr.len());
    for item in specs_arr {
        let slug = item
            .get("slug")
            .and_then(Value::as_str)
            .ok_or("Missing slug")?
            .to_string();
        let wps = item
            .get("waypoints")
            .and_then(Value::as_array)
            .ok_or("Missing waypoints")?;
        let mut waypoints = Vec::with_capacity(wps.len());
        for wp in wps {
            let arr = wp.as_array().ok_or("Invalid waypoint")?;
            let lon = arr.first().and_then(Value::as_f64).ok_or("Invalid lon")? as f32;
            let lat = arr.get(1).and_then(Value::as_f64).ok_or("Invalid lat")? as f32;
            waypoints.push([lon, lat]);
        }
        inputs.push(RouteInput { slug, waypoints });
    }

    eprintln!("Loading routing graph from {graph_path}...");
    let engine = RoutingEngine::load(&graph_path)?;

    let mut routed: Vec<RoutedSpec> = Vec::with_capacity(inputs.len());
    for inp in &inputs {
        let mut combined: Vec<[f32; 2]> = Vec::new();
        let mut total_km = 0.0;
        for seg in inp.waypoints.windows(2) {
            let out = engine.find_route(seg[0][0], seg[0][1], seg[1][0], seg[1][1])?;
            let start_idx = usize::from(!combined.is_empty());
            combined.extend_from_slice(&out.coordinates[start_idx..]);
            total_km += f64::from(out.distance_km);
        }
        let bbox = compute_padded_bbox(&combined, 0.04);
        eprintln!(
            "  Routed {}: {} pts, {:.2} km",
            inp.slug,
            combined.len(),
            total_km
        );
        routed.push(RoutedSpec {
            slug: inp.slug.clone(),
            coordinates: combined,
            distance_km: total_km,
            bbox,
        });
    }

    eprintln!("Pass 1/3: collecting nodes & water relations in {pbf_path}...");
    let mut places_by_route: Vec<Vec<Value>> = vec![Vec::new(); routed.len()];
    let mut bbox_nodes: HashMap<i64, [f64; 2]> = HashMap::new();
    let mut rel_outer_ways: Vec<Vec<i64>> = Vec::new();
    let mut rel_way_ids: HashSet<i64> = HashSet::new();

    ElementReader::from_path(&pbf_path)?.for_each(|el| match el {
        Element::Node(n) => {
            let (lon, lat) = (n.lon(), n.lat());
            if !routed.iter().any(|r| in_bbox(lon, lat, &r.bbox)) {
                return;
            }
            bbox_nodes.insert(n.id(), [lon, lat]);
            if let Some(base) = classify_element("node", n.id(), n.tags(), true)
                && matches!(base.kind, "peak" | "hut" | "saddle")
            {
                let rec = json!({
                    "id": format!("osm-node-{}", base.osm_id),
                    "name": base.name,
                    "kind": base.kind,
                    "elevation_m": base.elevation_m,
                    "lon": lon,
                    "lat": lat,
                    "importance": base.importance,
                });
                for (idx, r) in routed.iter().enumerate() {
                    if in_bbox(lon, lat, &r.bbox) {
                        places_by_route[idx].push(rec.clone());
                    }
                }
            }
        }
        Element::DenseNode(n) => {
            let (lon, lat) = (n.lon(), n.lat());
            if !routed.iter().any(|r| in_bbox(lon, lat, &r.bbox)) {
                return;
            }
            bbox_nodes.insert(n.id(), [lon, lat]);
            if let Some(base) = classify_element("node", n.id(), n.tags(), true)
                && matches!(base.kind, "peak" | "hut" | "saddle")
            {
                let rec = json!({
                    "id": format!("osm-node-{}", base.osm_id),
                    "name": base.name,
                    "kind": base.kind,
                    "elevation_m": base.elevation_m,
                    "lon": lon,
                    "lat": lat,
                    "importance": base.importance,
                });
                for (idx, r) in routed.iter().enumerate() {
                    if in_bbox(lon, lat, &r.bbox) {
                        places_by_route[idx].push(rec.clone());
                    }
                }
            }
        }
        Element::Relation(r) => {
            let is_mp = r.tags().any(|(k, v)| k == "type" && v == "multipolygon");
            if !is_mp || !is_water_area_tags(r.tags()) {
                return;
            }
            let mut outers = Vec::new();
            for m in r.members() {
                if m.member_type == RelMemberType::Way && m.role().unwrap_or("") != "inner" {
                    outers.push(m.member_id);
                    rel_way_ids.insert(m.member_id);
                }
            }
            if !outers.is_empty() {
                rel_outer_ways.push(outers);
            }
        }
        Element::Way(_) => {}
    })?;
    eprintln!(
        "  Collected {} bbox nodes and {} water relations.",
        bbox_nodes.len(),
        rel_outer_ways.len()
    );

    eprintln!("Pass 2/2: scanning water ways & hut building ways...");
    let mut water_by_route: Vec<Vec<Vec<[f64; 2]>>> = vec![Vec::new(); routed.len()];
    let mut rel_ways: HashMap<i64, Vec<i64>> = HashMap::new();
    let mut way_places: Vec<WayPlaceCandidate> = Vec::new();

    ElementReader::from_path(&pbf_path)?.for_each(|el| {
        let Element::Way(w) = el else { return };
        let wid = w.id();
        let in_rel = rel_way_ids.contains(&wid);
        let is_water = !in_rel && is_water_area_tags(w.tags());
        let place_base = if !in_rel && !is_water {
            classify_element("way", wid, w.tags(), false)
                .filter(|b| matches!(b.kind, "peak" | "hut" | "saddle"))
        } else {
            None
        };

        if !in_rel && !is_water && place_base.is_none() {
            return;
        }

        let refs: Vec<i64> = w.refs().collect();
        if refs.len() < 2 {
            return;
        }
        // Fast reject unless at least one node falls inside one of our route bboxes.
        if !refs.iter().any(|nid| bbox_nodes.contains_key(nid)) {
            return;
        }

        if in_rel {
            rel_ways.insert(wid, refs);
        } else if is_water {
            if let Some(ring) = resolve_ring(&refs, &bbox_nodes) {
                let first = ring[0];
                for (idx, r) in routed.iter().enumerate() {
                    if in_bbox(first[0], first[1], &r.bbox) {
                        water_by_route[idx].push(ring.clone());
                    }
                }
            }
        } else if let Some(base) = place_base {
            way_places.push(WayPlaceCandidate {
                id: format!("osm-way-{}", base.osm_id),
                name: base.name,
                kind: base.kind,
                elevation_m: base.elevation_m,
                importance: base.importance,
                refs,
            });
        }
    })?;

    for outer_ids in &rel_outer_ways {
        if !outer_ids.iter().any(|wid| rel_ways.contains_key(wid)) {
            continue;
        }
        for stitched in stitch_rings(outer_ids, &rel_ways) {
            if let Some(ring) = resolve_ring(&stitched, &bbox_nodes) {
                let first = ring[0];
                for (idx, r) in routed.iter().enumerate() {
                    if in_bbox(first[0], first[1], &r.bbox) {
                        water_by_route[idx].push(ring.clone());
                    }
                }
            }
        }
    }

    for wp in way_places {
        let mut sum_lon = 0.0;
        let mut sum_lat = 0.0;
        let mut count = 0usize;
        for nid in &wp.refs {
            if let Some(&[lon, lat]) = bbox_nodes.get(nid) {
                sum_lon += lon;
                sum_lat += lat;
                count += 1;
            }
        }
        if count == 0 {
            continue;
        }
        let lon = sum_lon / count as f64;
        let lat = sum_lat / count as f64;
        let rec = json!({
            "id": wp.id,
            "name": wp.name,
            "kind": wp.kind,
            "elevation_m": wp.elevation_m,
            "lon": lon,
            "lat": lat,
            "importance": wp.importance,
        });
        for (idx, r) in routed.iter().enumerate() {
            if in_bbox(lon, lat, &r.bbox) {
                places_by_route[idx].push(rec.clone());
            }
        }
    }

    let output: Vec<Value> = routed
        .iter()
        .enumerate()
        .map(|(idx, r)| {
            json!({
                "slug": r.slug,
                "coordinates": r.coordinates,
                "distance_km": r.distance_km,
                "places": places_by_route[idx],
                "water_polygons": water_by_route[idx],
            })
        })
        .collect();

    println!("{}", serde_json::to_string(&output)?);
    Ok(())
}
