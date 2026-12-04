use osmpbf::{Element, ElementReader, RelMemberType};
use serde_json::json;
use std::collections::{HashMap, HashSet};
use std::fs::File;
use std::io::{BufWriter, Write};

fn color_order(c: &str) -> u8 {
    match c {
        "red" => 0,
        "blue" => 1,
        "green" => 2,
        "yellow" => 3,
        "black" => 4,
        _ => 5,
    }
}

fn normalize_color(raw: &str) -> Option<&'static str> {
    let c = raw.trim().to_lowercase();
    match c.as_str() {
        "red" | "czerwony" | "#ff0000" => Some("red"),
        "blue" | "niebieski" | "#0000ff" => Some("blue"),
        "green" | "zielony" | "#008000" => Some("green"),
        "yellow" | "żółty" | "zolty" | "#ffff00" => Some("yellow"),
        "black" | "czarny" | "#000000" => Some("black"),
        _ => None,
    }
}

fn extract_pttk_color<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> &'static str {
    let mut from_colour = None;
    for (k, v) in tags {
        if k == "osmc:symbol" {
            // Format e.g. "red:white:red_bar" -> take the first part
            if let Some(first) = v.split(':').next() {
                if let Some(c) = normalize_color(first) {
                    return c;
                }
            }
        }
        if k == "colour" || k == "color" {
            from_colour = normalize_color(v);
        }
    }
    from_colour.unwrap_or("other")
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let input = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "data/poland-trails.osm.pbf".to_string());
    let output = std::env::args()
        .nth(2)
        .unwrap_or_else(|| "data/trails.geojsonl".to_string());

    println!("1/3 Reading PTTK trail relations...");
    // way_id -> list of unique (color, name) pairs
    let mut way_trails: HashMap<i64, Vec<(&'static str, String)>> = HashMap::new();

    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Relation(r) = el {
            let is_hiking = r.tags().any(|(k, v)| k == "route" && v == "hiking");
            let has_osmc = r.tags().any(|(k, _)| k == "osmc:symbol");
            if !is_hiking || !has_osmc {
                return;
            }
            let color = extract_pttk_color(r.tags());
            if color == "other" {
                return;
            }
            let name = r
                .tags()
                .find(|(k, _)| *k == "name")
                .map(|(_, v)| v.to_string())
                .unwrap_or_default();

            for m in r.members() {
                if m.member_type == RelMemberType::Way {
                    let entry = way_trails.entry(m.member_id).or_default();
                    if !entry.iter().any(|(c, _)| *c == color) {
                        entry.push((color, name.clone()));
                    }
                }
            }
        }
    })?;

    println!(
        "2/3 Collecting segments (ways) for {} ways...",
        way_trails.len()
    );
    let mut ways: Vec<(i64, Vec<i64>)> = Vec::with_capacity(way_trails.len());
    let mut needed_nodes: HashSet<i64> = HashSet::new();

    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Way(w) = el {
            if way_trails.contains_key(&w.id()) {
                let refs: Vec<i64> = w.refs().collect();
                if refs.len() >= 2 {
                    for &id in &refs {
                        needed_nodes.insert(id);
                    }
                    ways.push((w.id(), refs));
                }
            }
        }
    })?;

    println!(
        "3/3 Loading {} coordinates and writing GeoJSONL...",
        needed_nodes.len()
    );
    let mut coords: HashMap<i64, [f64; 2]> = HashMap::with_capacity(needed_nodes.len());

    ElementReader::from_path(&input)?.for_each(|el| match el {
        Element::Node(n) if needed_nodes.contains(&n.id()) => {
            coords.insert(n.id(), [n.lon(), n.lat()]);
        }
        Element::DenseNode(n) if needed_nodes.contains(&n.id()) => {
            coords.insert(n.id(), [n.lon(), n.lat()]);
        }
        _ => {}
    })?;

    let mut out = BufWriter::new(File::create(&output)?);
    let mut written = 0usize;

    for (way_id, refs) in ways {
        let line: Vec<[f64; 2]> = refs
            .iter()
            .filter_map(|id| coords.get(id).copied())
            .collect();
        if line.len() < 2 {
            continue;
        }
        if let Some(trails) = way_trails.get(&way_id) {
            let mut sorted = trails.clone();
            sorted.sort_by_key(|(c, _)| color_order(c));

            let count = sorted.len() as f64;
            for (idx, (color, name)) in sorted.iter().enumerate() {
                let offset = (idx as f64) - (count - 1.0) / 2.0;

                let feature = json!({
                    "type": "Feature",
                    "properties": {
                        "color": color,
                        "name": name,
                        "offset": offset
                    },
                    "geometry": {
                        "type": "LineString",
                        "coordinates": line
                    }
                });
                writeln!(out, "{feature}")?;
                written += 1;
            }
        }
    }

    println!("Done! Saved {written} trail segments to {output}");
    Ok(())
}
