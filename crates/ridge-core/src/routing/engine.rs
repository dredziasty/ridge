use serde::{Deserialize, Serialize};
use std::cmp::Ordering;
use std::collections::{BinaryHeap, HashMap};
use std::time::Instant;
use tracing::info;

const GRID_SCALE: f64 = 100.0; // grid cell ~0.01° (~0.7–1.1 km)
const MAX_SNAP_RADIUS_CELLS: i32 = 5; // maximum trail search radius (~5 km)

#[derive(Debug, thiserror::Error)]
pub enum RoutingError {
    #[error("Failed to read graph file '{path}': {source}")]
    Io {
        path: String,
        #[source]
        source: std::io::Error,
    },
    #[error("Failed to decode graph file '{path}': {source}")]
    Decode {
        path: String,
        #[source]
        source: postcard::Error,
    },
    #[error("Routing engine is still loading, please try again in a moment")]
    NotReady,
    #[error("Start point is too far from trails and roads")]
    StartPointOutOfRange,
    #[error("End point is too far from trails and roads")]
    EndPointOutOfRange,
    #[error("No connection between the selected points")]
    NoConnection,
    #[error("Routing task failed: {0}")]
    TaskJoin(String),
}

#[derive(Serialize, Deserialize)]
pub struct TrailGraph {
    pub coords: Vec<[f32; 2]>, // [lon, lat]
    pub offsets: Vec<u32>,
    pub targets: Vec<u32>,
    pub weights: Vec<f32>,
}

#[derive(Serialize)]
pub struct RouteOutput {
    pub coordinates: Vec<[f32; 2]>,
    pub distance_km: f32,
}

pub struct RoutingEngine {
    graph: TrailGraph,
    grid: HashMap<(i32, i32), Vec<u32>>,
}

#[derive(Copy, Clone)]
struct AStarNode {
    f_cost: f32,
    g_cost: f32,
    node: u32,
}

impl Eq for AStarNode {}
impl PartialEq for AStarNode {
    fn eq(&self, other: &Self) -> bool {
        self.node == other.node
    }
}
impl Ord for AStarNode {
    fn cmp(&self, other: &Self) -> Ordering {
        other.f_cost.total_cmp(&self.f_cost) // Min-heap
    }
}
impl PartialOrd for AStarNode {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

fn cell(lon: f32, lat: f32) -> (i32, i32) {
    (
        ((lon as f64) * GRID_SCALE).floor() as i32,
        ((lat as f64) * GRID_SCALE).floor() as i32,
    )
}

pub fn haversine_m(a: [f32; 2], b: [f32; 2]) -> f32 {
    let r = 6_371_000.0_f64;
    let dlat = ((b[1] - a[1]) as f64).to_radians();
    let dlon = ((b[0] - a[0]) as f64).to_radians();
    let lat1 = (a[1] as f64).to_radians();
    let lat2 = (b[1] as f64).to_radians();
    let h = (dlat / 2.0).sin().powi(2) + lat1.cos() * lat2.cos() * (dlon / 2.0).sin().powi(2);
    (2.0 * r * h.sqrt().asin()) as f32
}

impl RoutingEngine {
    pub fn load(path: &str) -> Result<Self, RoutingError> {
        let t0 = Instant::now();
        info!(path = %path, "Loading graph...");

        let bytes = std::fs::read(path).map_err(|source| RoutingError::Io {
            path: path.to_string(),
            source,
        })?;
        let graph: TrailGraph =
            postcard::from_bytes(&bytes).map_err(|source| RoutingError::Decode {
                path: path.to_string(),
                source,
            })?;
        drop(bytes);

        info!(nodes = graph.coords.len(), "Building spatial index...");
        let mut grid: HashMap<(i32, i32), Vec<u32>> = HashMap::new();
        for (idx, &[lon, lat]) in graph.coords.iter().enumerate() {
            grid.entry(cell(lon, lat)).or_default().push(idx as u32);
        }

        info!(
            elapsed_s = format_args!("{:.2}", t0.elapsed().as_secs_f32()),
            cells = grid.len(),
            "Routing engine ready"
        );

        Ok(Self { graph, grid })
    }

    fn snap_to_nearest(&self, lon: f32, lat: f32) -> Option<u32> {
        let (cx, cy) = cell(lon, lat);
        let cos_lat = lat.to_radians().cos();

        let mut best_idx: Option<u32> = None;
        let mut best_d2 = f32::MAX;

        for r in 0..=MAX_SNAP_RADIUS_CELLS {
            for dx in -r..=r {
                for dy in -r..=r {
                    if r > 0 && dx.abs() != r && dy.abs() != r {
                        continue;
                    }
                    if let Some(nodes) = self.grid.get(&(cx + dx, cy + dy)) {
                        for &idx in nodes {
                            let [x, y] = self.graph.coords[idx as usize];
                            let d_lon = (x - lon) * cos_lat;
                            let d_lat = y - lat;
                            let d2 = d_lon * d_lon + d_lat * d_lat;
                            if d2 < best_d2 {
                                best_d2 = d2;
                                best_idx = Some(idx);
                            }
                        }
                    }
                }
            }
            if best_idx.is_some() && r >= 1 {
                break;
            }
        }

        best_idx
    }

    pub fn find_route(
        &self,
        lon1: f32,
        lat1: f32,
        lon2: f32,
        lat2: f32,
    ) -> Result<RouteOutput, RoutingError> {
        let start = self
            .snap_to_nearest(lon1, lat1)
            .ok_or(RoutingError::StartPointOutOfRange)?;
        let goal = self
            .snap_to_nearest(lon2, lat2)
            .ok_or(RoutingError::EndPointOutOfRange)?;

        if start == goal {
            return Ok(RouteOutput {
                coordinates: vec![self.graph.coords[start as usize]],
                distance_km: 0.0,
            });
        }

        let goal_coord = self.graph.coords[goal as usize];
        let mut g_score: HashMap<u32, f32> = HashMap::with_capacity(4096);
        let mut came_from: HashMap<u32, u32> = HashMap::with_capacity(4096);
        let mut heap = BinaryHeap::with_capacity(4096);

        g_score.insert(start, 0.0);
        heap.push(AStarNode {
            f_cost: haversine_m(self.graph.coords[start as usize], goal_coord),
            g_cost: 0.0,
            node: start,
        });

        while let Some(AStarNode { g_cost, node, .. }) = heap.pop() {
            if node == goal {
                let mut path = Vec::new();
                let mut curr = goal;
                path.push(self.graph.coords[curr as usize]);
                while let Some(&prev) = came_from.get(&curr) {
                    path.push(self.graph.coords[prev as usize]);
                    if prev == start {
                        break;
                    }
                    curr = prev;
                }
                path.reverse();

                let real_distance_m: f32 = path.windows(2).map(|w| haversine_m(w[0], w[1])).sum();

                return Ok(RouteOutput {
                    coordinates: path,
                    distance_km: real_distance_m / 1000.0,
                });
            }

            if g_cost > *g_score.get(&node).unwrap_or(&f32::INFINITY) {
                continue;
            }

            let start_edge = self.graph.offsets[node as usize] as usize;
            let end_edge = self.graph.offsets[node as usize + 1] as usize;

            for edge_idx in start_edge..end_edge {
                let next = self.graph.targets[edge_idx];
                let tentative_g = g_cost + self.graph.weights[edge_idx];

                if tentative_g < *g_score.get(&next).unwrap_or(&f32::INFINITY) {
                    came_from.insert(next, node);
                    g_score.insert(next, tentative_g);
                    let f = tentative_g + haversine_m(self.graph.coords[next as usize], goal_coord);
                    heap.push(AStarNode {
                        f_cost: f,
                        g_cost: tentative_g,
                        node: next,
                    });
                }
            }
        }

        Err(RoutingError::NoConnection)
    }
}
