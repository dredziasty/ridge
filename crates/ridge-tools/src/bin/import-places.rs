use osmpbf::{Element, ElementReader, RelMemberType};
use ridge_tools::places::{
    PendingRelation, PendingWay, PlaceRecord, centroid_from_node_ids, classify_element,
    deduplicate_records, import_records_to_db,
};
use std::collections::{HashMap, HashSet};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    dotenvy::dotenv().ok();

    let input = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "data/poland-latest.osm.pbf".to_string());
    let database_url =
        std::env::var("DATABASE_URL").expect("DATABASE_URL must be set in .env or environment");

    println!("1/4 Scanning nodes, ways, and relations in {input}...");
    let mut records: Vec<PlaceRecord> = Vec::with_capacity(72_000);
    let mut pending_ways: Vec<PendingWay> = Vec::new();
    let mut pending_relations: Vec<PendingRelation> = Vec::new();
    let mut needed_nodes: HashSet<i64> = HashSet::new();
    let mut needed_rel_ways: HashSet<i64> = HashSet::new();

    ElementReader::from_path(&input)?.for_each(|el| match el {
        Element::Node(n) => {
            if let Some(base) = classify_element("node", n.id(), n.tags(), true) {
                records.push(PlaceRecord {
                    base,
                    lon: n.lon(),
                    lat: n.lat(),
                });
            }
        }
        Element::DenseNode(n) => {
            if let Some(base) = classify_element("node", n.id(), n.tags(), true) {
                records.push(PlaceRecord {
                    base,
                    lon: n.lon(),
                    lat: n.lat(),
                });
            }
        }
        Element::Way(w) => {
            if let Some(base) = classify_element("way", w.id(), w.tags(), false) {
                let node_refs: Vec<i64> = w.refs().collect();
                if !node_refs.is_empty() {
                    for &nid in &node_refs {
                        needed_nodes.insert(nid);
                    }
                    pending_ways.push(PendingWay { base, node_refs });
                }
            }
        }
        Element::Relation(r) => {
            if let Some(base) = classify_element("relation", r.id(), r.tags(), false) {
                let mut member_nodes = Vec::new();
                let mut member_ways = Vec::new();
                for m in r.members() {
                    match m.member_type {
                        RelMemberType::Node => {
                            needed_nodes.insert(m.member_id);
                            member_nodes.push(m.member_id);
                        }
                        RelMemberType::Way => {
                            if m.role().ok() != Some("inner") {
                                needed_rel_ways.insert(m.member_id);
                                member_ways.push(m.member_id);
                            }
                        }
                        _ => {}
                    }
                }
                if !member_nodes.is_empty() || !member_ways.is_empty() {
                    pending_relations.push(PendingRelation {
                        base,
                        member_nodes,
                        member_ways,
                    });
                }
            }
        }
    })?;

    println!(
        "    Found {} nodes, {} ways, {} relations.",
        records.len(),
        pending_ways.len(),
        pending_relations.len()
    );

    let mut rel_way_nodes: HashMap<i64, Vec<i64>> = HashMap::with_capacity(needed_rel_ways.len());
    if !needed_rel_ways.is_empty() {
        println!(
            "2/4 Resolving {} relation member ways...",
            needed_rel_ways.len()
        );
        ElementReader::from_path(&input)?.for_each(|el| {
            if let Element::Way(w) = el
                && needed_rel_ways.contains(&w.id())
            {
                let refs: Vec<i64> = w.refs().collect();
                for &nid in &refs {
                    needed_nodes.insert(nid);
                }
                rel_way_nodes.insert(w.id(), refs);
            }
        })?;
    } else {
        println!("2/4 No relation ways to resolve.");
    }

    let mut node_coords: HashMap<i64, [f64; 2]> = HashMap::with_capacity(needed_nodes.len());
    if !needed_nodes.is_empty() {
        println!(
            "3/4 Loading coordinates for {} referenced nodes...",
            needed_nodes.len()
        );
        ElementReader::from_path(&input)?.for_each(|el| {
            let (id, lon, lat) = match el {
                Element::Node(n) => (n.id(), n.lon(), n.lat()),
                Element::DenseNode(n) => (n.id(), n.lon(), n.lat()),
                _ => return,
            };
            if needed_nodes.contains(&id) {
                node_coords.insert(id, [lon, lat]);
            }
        })?;
    } else {
        println!("3/4 No referenced nodes to load.");
    }

    for pw in pending_ways {
        if let Some([lon, lat]) = centroid_from_node_ids(&pw.node_refs, &node_coords) {
            records.push(PlaceRecord {
                base: pw.base,
                lon,
                lat,
            });
        }
    }

    for pr in pending_relations {
        let mut all_nodes = pr.member_nodes;
        for wid in pr.member_ways {
            if let Some(refs) = rel_way_nodes.get(&wid) {
                all_nodes.extend_from_slice(refs);
            }
        }
        if let Some([lon, lat]) = centroid_from_node_ids(&all_nodes, &node_coords) {
            records.push(PlaceRecord {
                base: pr.base,
                lon,
                lat,
            });
        }
    }

    let before_dedup = records.len();
    let records = deduplicate_records(records);
    let total_aliases: usize = records.iter().map(|r| r.base.aliases.len()).sum();
    println!(
        "    Deduplicated {} -> {} places ({} aliases).",
        before_dedup,
        records.len(),
        total_aliases
    );

    println!("4/4 Writing places and aliases to PostgreSQL...");
    let (inserted_places, inserted_aliases) = import_records_to_db(&database_url, &records).await?;
    println!(
        "Done! Imported {inserted_places} places and {inserted_aliases} aliases into PostgreSQL."
    );
    Ok(())
}
