use osmpbf::{Element, ElementReader, RelMemberType};
use sqlx::postgres::PgPoolOptions;
use std::collections::{HashMap, HashSet};
use std::fmt::Write as _;

struct WaterRelation {
    outer_ways: Vec<i64>,
    inner_ways: Vec<i64>,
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

fn is_water_river_tags<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> bool {
    let mut river = false;
    for (k, v) in tags {
        match (k, v) {
            ("waterway", "river") | ("waterway", "canal") => river = true,
            ("tunnel", "yes") | ("tunnel", "culvert") | ("intermittent", "yes") => return false,
            _ => {}
        }
    }
    river
}

/// Joins open/closed OSM way node lists into closed rings (matching endpoints, reversing if needed).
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

    while let Some(mut current) = open.pop() {
        loop {
            let Some(&end_node) = current.last() else {
                break;
            };
            let Some(&start_node) = current.first() else {
                break;
            };
            if current.len() >= 4 && start_node == end_node {
                rings.push(current);
                break;
            }

            let found = open
                .iter()
                .position(|seg| seg.first() == Some(&end_node) || seg.last() == Some(&end_node));

            let Some(idx) = found else {
                break;
            };

            let mut seg = open.swap_remove(idx);
            if seg.last() == Some(&end_node) {
                seg.reverse();
            }
            current.extend_from_slice(&seg[1..]);
        }
    }

    rings
}

fn ring_coords(ring: &[i64], nodes: &HashMap<i64, [f64; 2]>) -> Option<Vec<[f64; 2]>> {
    let mut pts = Vec::with_capacity(ring.len());
    for &nid in ring {
        pts.push(*nodes.get(&nid)?);
    }
    if pts.len() < 4 {
        return None;
    }
    if pts.first() != pts.last() {
        pts.push(pts[0]);
    }
    Some(pts)
}

fn point_in_ring(p: [f64; 2], ring: &[[f64; 2]]) -> bool {
    let mut inside = false;
    let [px, py] = p;
    for pair in ring.windows(2) {
        let [x1, y1] = pair[0];
        let [x2, y2] = pair[1];
        if ((y1 > py) != (y2 > py)) && (px < (x2 - x1) * (py - y1) / (y2 - y1) + x1) {
            inside = !inside;
        }
    }
    inside
}

fn format_ring_wkt(out: &mut String, ring: &[[f64; 2]]) {
    out.push('(');
    for (i, &[lon, lat]) in ring.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        let _ = write!(out, "{lon:.7} {lat:.7}");
    }
    out.push(')');
}

fn polygon_wkt(outer: &[[f64; 2]], holes: &[Vec<[f64; 2]>]) -> String {
    let mut wkt = String::from("POLYGON(");
    format_ring_wkt(&mut wkt, outer);
    for hole in holes {
        wkt.push(',');
        format_ring_wkt(&mut wkt, hole);
    }
    wkt.push(')');
    wkt
}

fn linestring_wkt(pts: &[[f64; 2]]) -> String {
    let mut wkt = String::from("LINESTRING");
    format_ring_wkt(&mut wkt, pts);
    wkt
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    dotenvy::dotenv().ok();

    let input = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "data/poland-latest.osm.pbf".to_string());
    let database_url =
        std::env::var("DATABASE_URL").expect("DATABASE_URL must be set in .env or environment");

    println!("1/4 Scanning water multipolygon relations in {input}...");
    let mut relations: Vec<WaterRelation> = Vec::new();
    let mut rel_way_ids: HashSet<i64> = HashSet::new();

    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Relation(r) = el {
            let is_multipolygon = r.tags().any(|(k, v)| k == "type" && v == "multipolygon");
            if !is_multipolygon || !is_water_area_tags(r.tags()) {
                return;
            }

            let mut outer_ways = Vec::new();
            let mut inner_ways = Vec::new();
            for m in r.members() {
                if m.member_type != RelMemberType::Way {
                    continue;
                }
                match m.role().unwrap_or("") {
                    "inner" => {
                        inner_ways.push(m.member_id);
                        rel_way_ids.insert(m.member_id);
                    }
                    _ => {
                        outer_ways.push(m.member_id);
                        rel_way_ids.insert(m.member_id);
                    }
                }
            }

            if !outer_ways.is_empty() {
                relations.push(WaterRelation {
                    outer_ways,
                    inner_ways,
                });
            }
        }
    })?;
    println!("    Found {} water relations.", relations.len());

    println!("2/4 Scanning water polygons and rivers...");
    let mut rel_ways: HashMap<i64, Vec<i64>> = HashMap::with_capacity(rel_way_ids.len());
    let mut simple_polygons: Vec<Vec<i64>> = Vec::new();
    let mut rivers: Vec<Vec<i64>> = Vec::new();
    let mut needed_nodes: HashSet<i64> = HashSet::new();

    ElementReader::from_path(&input)?.for_each(|el| {
        if let Element::Way(w) = el {
            let wid = w.id();
            let in_rel = rel_way_ids.contains(&wid);
            let is_area = !in_rel && is_water_area_tags(w.tags());
            let is_river = !in_rel && !is_area && is_water_river_tags(w.tags());

            if !in_rel && !is_area && !is_river {
                return;
            }

            let refs: Vec<i64> = w.refs().collect();
            if refs.len() < 2 {
                return;
            }

            if in_rel {
                for &nid in &refs {
                    needed_nodes.insert(nid);
                }
                rel_ways.insert(wid, refs);
            } else if is_area {
                if refs.len() >= 4 && refs.first() == refs.last() {
                    for &nid in &refs {
                        needed_nodes.insert(nid);
                    }
                    simple_polygons.push(refs);
                }
            } else if is_river {
                for &nid in &refs {
                    needed_nodes.insert(nid);
                }
                rivers.push(refs);
            }
        }
    })?;

    println!(
        "    Found {} simple polygons, {} rivers, {} relation ways ({} unique nodes).",
        simple_polygons.len(),
        rivers.len(),
        rel_ways.len(),
        needed_nodes.len()
    );

    println!("3/4 Loading coordinates for water nodes...");
    let mut nodes: HashMap<i64, [f64; 2]> = HashMap::with_capacity(needed_nodes.len());
    ElementReader::from_path(&input)?.for_each(|el| {
        let (id, lon, lat) = match el {
            Element::Node(n) => (n.id(), n.lon(), n.lat()),
            Element::DenseNode(n) => (n.id(), n.lon(), n.lat()),
            _ => return,
        };
        if needed_nodes.contains(&id) {
            nodes.insert(id, [lon, lat]);
        }
    })?;

    let mut records: Vec<(&'static str, String)> = Vec::new();

    for ring in &simple_polygons {
        if let Some(pts) = ring_coords(ring, &nodes) {
            records.push(("polygon", polygon_wkt(&pts, &[])));
        }
    }

    for rel in &relations {
        let outers: Vec<Vec<[f64; 2]>> = stitch_rings(&rel.outer_ways, &rel_ways)
            .into_iter()
            .filter_map(|r| ring_coords(&r, &nodes))
            .collect();
        if outers.is_empty() {
            continue;
        }

        let inners: Vec<Vec<[f64; 2]>> = stitch_rings(&rel.inner_ways, &rel_ways)
            .into_iter()
            .filter_map(|r| ring_coords(&r, &nodes))
            .collect();

        let mut holes_by_outer: Vec<Vec<Vec<[f64; 2]>>> = vec![Vec::new(); outers.len()];
        for hole in inners {
            let sample = hole[0];
            if let Some(idx) = outers.iter().position(|o| point_in_ring(sample, o)) {
                holes_by_outer[idx].push(hole);
            }
        }

        for (outer, holes) in outers.into_iter().zip(holes_by_outer) {
            records.push(("polygon", polygon_wkt(&outer, &holes)));
        }
    }

    for river in &rivers {
        let mut pts = Vec::with_capacity(river.len());
        let mut ok = true;
        for &nid in river {
            match nodes.get(&nid) {
                Some(&pt) => pts.push(pt),
                None => {
                    ok = false;
                    break;
                }
            }
        }
        if ok && pts.len() >= 2 {
            records.push(("river", linestring_wkt(&pts)));
        }
    }

    println!(
        "4/4 Writing {} water features to PostgreSQL/PostGIS...",
        records.len()
    );

    let db = PgPoolOptions::new()
        .max_connections(4)
        .connect(&database_url)
        .await?;

    let mut tx = db.begin().await?;
    sqlx::query("TRUNCATE TABLE water_features")
        .execute(&mut *tx)
        .await?;

    let mut inserted = 0usize;
    for chunk in records.chunks(500) {
        let kinds: Vec<&str> = chunk.iter().map(|(k, _)| *k).collect();
        let wkts: Vec<&str> = chunk.iter().map(|(_, w)| w.as_str()).collect();

        let res = sqlx::query(
            "INSERT INTO water_features (kind, geom)
             SELECT k, ST_MakeValid(ST_GeomFromText(w, 4326))
             FROM UNNEST($1::text[], $2::text[]) AS t(k, w)",
        )
        .bind(&kinds)
        .bind(&wkts)
        .execute(&mut *tx)
        .await?;

        inserted += res.rows_affected() as usize;
    }

    tx.commit().await?;
    println!("Done! Imported {inserted} water features into PostGIS.");
    Ok(())
}
