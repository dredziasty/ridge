use osmpbf::{Element, ElementReader, RelMemberType};
use ridge_core::routing::{TrailGraph, haversine_m};
use std::collections::{HashMap, HashSet};
use std::fs::File;
use std::io::Write;

const NON_TRAIL_PENALTY: f32 = 6.0;
// Grid cell size: ~0.02 degrees ≈ 1.5–2.2 km
const GRID_SCALE: f64 = 50.0;

fn cell(lon: f64, lat: f64) -> (i32, i32) {
    (
        (lon * GRID_SCALE).floor() as i32,
        (lat * GRID_SCALE).floor() as i32,
    )
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let input = std::env::args()
        .nth(1)
        .expect("Usage: build-graph <input.osm.pbf> <output.bin>");
    let output = std::env::args()
        .nth(2)
        .expect("Provide the output .bin path");

    println!("1/5 Collecting PTTK trails...");
    let mut trail_way_ids: HashSet<i64> = HashSet::new();
    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Relation(r) = el {
            if r.tags().any(|(k, v)| k == "route" && v == "hiking") {
                for m in r.members() {
                    if m.member_type == RelMemberType::Way {
                        trail_way_ids.insert(m.member_id);
                    }
                }
            }
        }
    })?;

    println!("2/5 Collecting trail nodes to build the corridor...");
    let mut trail_node_ids: HashSet<i64> = HashSet::new();
    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Way(w) = el {
            if trail_way_ids.contains(&w.id()) {
                for id in w.refs() {
                    trail_node_ids.insert(id);
                }
            }
        }
    })?;

    // Build a grid of cells within ~2-3 km of any trail
    let mut allowed_cells: HashSet<(i32, i32)> = HashSet::new();
    let mut all_nodes: HashMap<i64, [f32; 2]> = HashMap::new();

    println!("3/5 Loading coordinates and corridor grid...");
    ElementReader::from_path(&input)?.for_each(|el| {
        let (id, lon, lat) = match el {
            Element::Node(n) => (n.id(), n.lon(), n.lat()),
            Element::DenseNode(n) => (n.id(), n.lon(), n.lat()),
            _ => return,
        };

        if trail_node_ids.contains(&id) {
            let (cx, cy) = cell(lon, lat);
            for dx in -1..=1 {
                for dy in -1..=1 {
                    allowed_cells.insert((cx + dx, cy + dy));
                }
            }
        }
        all_nodes.insert(id, [lon as f32, lat as f32]);
    })?;

    println!("4/5 Filtering roads in the trail corridor...");
    let mut ways: Vec<(Vec<i64>, bool, bool)> = Vec::new();
    let mut node_to_idx: HashMap<i64, u32> = HashMap::new();

    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Way(w) = el {
            let is_trail = trail_way_ids.contains(&w.id());

            if !is_trail {
                let mut useful_highway = false;
                let mut blocked = false;
                for (k, v) in w.tags() {
                    if k == "highway"
                        && matches!(
                            v,
                            "path"
                                | "track"
                                | "steps"
                                | "bridleway"
                                | "residential"
                                | "unclassified"
                                | "tertiary"
                                | "secondary"
                        )
                    {
                        useful_highway = true;
                    }
                    if (k == "access" && (v == "private" || v == "no"))
                        || (k == "foot" && (v == "no" || v == "private"))
                    {
                        blocked = true;
                    }
                }
                if !useful_highway || blocked {
                    return;
                }
            }

            let refs: Vec<i64> = w.refs().collect();
            if refs.len() < 2 {
                return;
            }

            // For regular roads, check whether at least the first point lies in the trail corridor
            if !is_trail {
                let Some(&[lon, lat]) = all_nodes.get(&refs[0]) else {
                    return;
                };
                if !allowed_cells.contains(&cell(lon as f64, lat as f64)) {
                    return;
                }
            }

            let oneway = is_trail && w.tags().any(|(k, v)| k == "oneway" && v == "yes");
            for &id in &refs {
                if all_nodes.contains_key(&id) {
                    let next_idx = node_to_idx.len() as u32;
                    node_to_idx.entry(id).or_insert(next_idx);
                }
            }
            ways.push((refs, oneway, is_trail));
        }
    })?;

    println!(
        "{} nodes remain in {} segments.",
        node_to_idx.len(),
        ways.len()
    );
    println!("5/5 Building CSR graph...");

    let mut coords = vec![[0.0_f32; 2]; node_to_idx.len()];
    for (&osm_id, &idx) in &node_to_idx {
        coords[idx as usize] = all_nodes[&osm_id];
    }
    drop(all_nodes); // free RAM before building CSR

    let mut adj: Vec<Vec<(u32, f32)>> = vec![Vec::new(); coords.len()];
    for (refs, oneway, is_trail) in ways {
        let mult = if is_trail { 1.0 } else { NON_TRAIL_PENALTY };
        for pair in refs.windows(2) {
            let (Some(&u), Some(&v)) = (node_to_idx.get(&pair[0]), node_to_idx.get(&pair[1]))
            else {
                continue;
            };
            let cost = haversine_m(coords[u as usize], coords[v as usize]) * mult;
            adj[u as usize].push((v, cost));
            if !oneway {
                adj[v as usize].push((u, cost));
            }
        }
    }

    let mut offsets = Vec::with_capacity(coords.len() + 1);
    let mut targets = Vec::new();
    let mut weights = Vec::new();

    for neighbors in adj {
        offsets.push(targets.len() as u32);
        for (t, w) in neighbors {
            targets.push(t);
            weights.push(w);
        }
    }
    offsets.push(targets.len() as u32);

    let graph = TrailGraph {
        coords,
        offsets,
        targets,
        weights,
    };
    let bytes = postcard::to_allocvec(&graph)?;

    let mut file = File::create(&output)?;
    file.write_all(&bytes)?;
    println!(
        "Done! Saved {} ({:.2} MB)",
        output,
        bytes.len() as f64 / 1_048_576.0
    );
    Ok(())
}
