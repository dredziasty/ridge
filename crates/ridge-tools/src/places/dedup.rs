use super::model::PlaceRecord;
use std::collections::HashMap;

pub fn centroid_from_node_ids(
    node_ids: &[i64],
    coords: &HashMap<i64, [f64; 2]>,
) -> Option<[f64; 2]> {
    let slice = if node_ids.len() >= 4 && node_ids.first() == node_ids.last() {
        &node_ids[..node_ids.len() - 1]
    } else {
        node_ids
    };

    let mut sum_lon = 0.0;
    let mut sum_lat = 0.0;
    let mut count = 0usize;

    for nid in slice {
        if let Some(&[lon, lat]) = coords.get(nid) {
            sum_lon += lon;
            sum_lat += lat;
            count += 1;
        }
    }

    if count == 0 {
        None
    } else {
        Some([sum_lon / count as f64, sum_lat / count as f64])
    }
}

fn osm_type_priority(osm_type: &str) -> u8 {
    match osm_type {
        "node" => 3,
        "way" => 2,
        _ => 1,
    }
}

/// Remove near-identical duplicates (e.g. a hut tagged on both a node and its building way).
pub fn deduplicate_records(mut records: Vec<PlaceRecord>) -> Vec<PlaceRecord> {
    records.sort_by(|a, b| {
        b.base
            .importance
            .cmp(&a.base.importance)
            .then_with(|| b.base.elevation_m.cmp(&a.base.elevation_m))
            .then_with(|| {
                osm_type_priority(b.base.osm_type).cmp(&osm_type_priority(a.base.osm_type))
            })
            .then_with(|| a.base.osm_id.cmp(&b.base.osm_id))
    });

    let mut kept: Vec<PlaceRecord> = Vec::with_capacity(records.len());
    let mut by_key: HashMap<(&'static str, String), Vec<(f64, f64)>> = HashMap::new();

    for rec in records {
        let key = (rec.base.kind, rec.base.name_norm.clone());
        let coords = by_key.entry(key).or_default();
        let is_dup = coords.iter().any(|&(lon, lat)| {
            (lon - rec.lon).abs() < 0.0025 && (lat - rec.lat).abs() < 0.002
        });
        if !is_dup {
            coords.push((rec.lon, rec.lat));
            kept.push(rec);
        }
    }

    kept
}
