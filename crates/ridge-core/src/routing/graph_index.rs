use super::types::{FastU32Map, FastU32Set, RoutingError, TrailGraph};
use std::collections::{HashMap, VecDeque};

const GRID_SCALE: f64 = 100.0; // grid cell ~0.01° (~0.7–1.1 km)
const MAX_SNAP_RADIUS_CELLS: i32 = 5; // maximum trail search radius (~5 km)
const MIN_SUBSTANTIAL_COMPONENT_NODES: u32 = 50;
const WEIGHT_MATCH_EPS: f32 = 1e-4;

/// Compact representation of asymmetric (one-way) edges enabling exact reverse traversal
/// without storing a full duplicate reverse CSR array.
pub(crate) struct ReverseOverrides {
    /// Forward edge indices `(u -> v, w)` that have no matching `(v -> u, w)` edge.
    pub(crate) asym_forward_edges: FastU32Set,
    /// Incoming asymmetric edges keyed by target node `v -> [(u, w), ...]`.
    pub(crate) asym_incoming: FastU32Map<Vec<(u32, f32)>>,
}

impl ReverseOverrides {
    pub(crate) fn build(graph: &TrailGraph) -> Self {
        let mut asym_forward_edges = FastU32Set::default();
        let mut asym_incoming: FastU32Map<Vec<(u32, f32)>> = FastU32Map::default();
        let num_nodes = graph.coords.len();

        for u in 0..num_nodes {
            let su = graph.offsets[u] as usize;
            let eu = graph.offsets[u + 1] as usize;
            for ei in su..eu {
                let v = graph.targets[ei] as usize;
                let w = graph.weights[ei];
                if u == v {
                    continue;
                }
                let sv = graph.offsets[v] as usize;
                let ev = graph.offsets[v + 1] as usize;
                let has_reverse = (sv..ev).any(|ej| {
                    graph.targets[ej] as usize == u && (graph.weights[ej] - w).abs() <= WEIGHT_MATCH_EPS
                });
                if !has_reverse {
                    asym_forward_edges.insert(ei as u32);
                    asym_incoming.entry(v as u32).or_default().push((u as u32, w));
                }
            }
        }

        Self {
            asym_forward_edges,
            asym_incoming,
        }
    }

    #[inline]
    pub(crate) fn is_symmetric_edge(&self, edge_idx: u32) -> bool {
        self.asym_forward_edges.is_empty() || !self.asym_forward_edges.contains(&edge_idx)
    }
}

pub(crate) struct SpatialIndex {
    grid: HashMap<(i32, i32), Vec<u32>>,
    comp_id: Vec<u32>,
    comp_sizes: Vec<u32>,
    largest_comp_size: u32,
}

impl SpatialIndex {
    pub(crate) fn build(graph: &TrailGraph, reverse: &ReverseOverrides) -> Self {
        let mut grid: HashMap<(i32, i32), Vec<u32>> = HashMap::new();
        for (idx, &[lon, lat]) in graph.coords.iter().enumerate() {
            grid.entry(cell(lon, lat)).or_default().push(idx as u32);
        }

        let (comp_id, comp_sizes, largest_comp_size) = build_weak_components(graph, reverse);
        Self {
            grid,
            comp_id,
            comp_sizes,
            largest_comp_size,
        }
    }

    pub(crate) fn cell_count(&self) -> usize {
        self.grid.len()
    }

    pub(crate) fn component_count(&self) -> usize {
        self.comp_sizes.len()
    }

    #[inline]
    pub(crate) fn same_component(&self, a: u32, b: u32) -> bool {
        self.comp_id[a as usize] == self.comp_id[b as usize]
    }

    /// Snaps `(lon1, lat1)` and `(lon2, lat2)` to graph nodes, preferring a shared connected
    /// component so clicks near isolated dead-end fragments do not fail or trigger full-graph scans.
    pub(crate) fn snap_pair(
        &self,
        coords: &[[f32; 2]],
        lon1: f32,
        lat1: f32,
        lon2: f32,
        lat2: f32,
    ) -> Result<(u32, u32), RoutingError> {
        let (raw_start, raw_start_d2) = self
            .snap_with_filter(coords, lon1, lat1, |_| true)
            .ok_or(RoutingError::StartPointOutOfRange)?;
        let (raw_goal, raw_goal_d2) = self
            .snap_with_filter(coords, lon2, lat2, |_| true)
            .ok_or(RoutingError::EndPointOutOfRange)?;

        if self.same_component(raw_start, raw_goal) {
            return Ok((raw_start, raw_goal));
        }

        let start_comp = self.comp_id[raw_start as usize];
        let goal_comp = self.comp_id[raw_goal as usize];

        let mut best_pair: Option<(u32, u32, f32)> = None;

        // Option 1: keep raw_start, snap goal into start's component.
        if let Some((alt_goal, alt_goal_d2)) =
            self.snap_with_filter(coords, lon2, lat2, |n| self.comp_id[n as usize] == start_comp)
        {
            consider_candidate(&mut best_pair, raw_start, alt_goal, raw_start_d2 + alt_goal_d2);
        }

        // Option 2: keep raw_goal, snap start into goal's component.
        if let Some((alt_start, alt_start_d2)) =
            self.snap_with_filter(coords, lon1, lat1, |n| self.comp_id[n as usize] == goal_comp)
        {
            consider_candidate(&mut best_pair, alt_start, raw_goal, alt_start_d2 + raw_goal_d2);
        }

        // Option 3: both raw snaps landed on distinct small fragments — snap both into substantial components.
        if best_pair.is_none() && self.largest_comp_size >= MIN_SUBSTANTIAL_COMPONENT_NODES {
            let is_substantial = |n: u32| {
                self.comp_sizes[self.comp_id[n as usize] as usize] >= MIN_SUBSTANTIAL_COMPONENT_NODES
            };
            if let (Some((s, sd2)), Some((g, gd2))) = (
                self.snap_with_filter(coords, lon1, lat1, is_substantial),
                self.snap_with_filter(coords, lon2, lat2, is_substantial),
            ) {
                if self.same_component(s, g) {
                    consider_candidate(&mut best_pair, s, g, sd2 + gd2);
                } else {
                    let sc = self.comp_id[s as usize];
                    let gc = self.comp_id[g as usize];
                    if let Some((ag, agd2)) =
                        self.snap_with_filter(coords, lon2, lat2, |n| self.comp_id[n as usize] == sc)
                    {
                        consider_candidate(&mut best_pair, s, ag, sd2 + agd2);
                    }
                    if let Some((as_, asd2)) =
                        self.snap_with_filter(coords, lon1, lat1, |n| self.comp_id[n as usize] == gc)
                    {
                        consider_candidate(&mut best_pair, as_, g, asd2 + gd2);
                    }
                }
            }
        }

        best_pair
            .map(|(s, g, _)| (s, g))
            .ok_or(RoutingError::NoConnection)
    }

    fn snap_with_filter<F>(
        &self,
        coords: &[[f32; 2]],
        lon: f32,
        lat: f32,
        mut predicate: F,
    ) -> Option<(u32, f32)>
    where
        F: FnMut(u32) -> bool,
    {
        let (cx, cy) = cell(lon, lat);
        let cos_lat = lat.to_radians().cos();

        let mut best_idx: Option<u32> = None;
        let mut best_d2 = f32::MAX;
        let mut first_hit_ring: Option<i32> = None;

        for r in 0..=MAX_SNAP_RADIUS_CELLS {
            for dx in -r..=r {
                for dy in -r..=r {
                    if r > 0 && dx.abs() != r && dy.abs() != r {
                        continue;
                    }
                    if let Some(nodes) = self.grid.get(&(cx + dx, cy + dy)) {
                        for &idx in nodes {
                            if !predicate(idx) {
                                continue;
                            }
                            let [x, y] = coords[idx as usize];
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
            if best_idx.is_some() {
                let hit_r = *first_hit_ring.get_or_insert(r);
                // Check one extra ring after first hit so corners cannot beat closer edge neighbors.
                if r >= hit_r + 1 {
                    break;
                }
            }
        }

        best_idx.map(|idx| (idx, best_d2))
    }
}

fn consider_candidate(best: &mut Option<(u32, u32, f32)>, s: u32, g: u32, score: f32) {
    if best.is_none_or(|(_, _, prev)| score < prev) {
        *best = Some((s, g, score));
    }
}

fn build_weak_components(
    graph: &TrailGraph,
    reverse: &ReverseOverrides,
) -> (Vec<u32>, Vec<u32>, u32) {
    let n = graph.coords.len();
    let mut comp_id = vec![u32::MAX; n];
    let mut comp_sizes = Vec::new();
    let mut largest = 0_u32;
    let mut queue = VecDeque::new();

    for start in 0..n {
        if comp_id[start] != u32::MAX {
            continue;
        }
        let cid = comp_sizes.len() as u32;
        let mut size = 0_u32;
        comp_id[start] = cid;
        queue.push_back(start as u32);

        while let Some(u) = queue.pop_front() {
            size += 1;
            let su = graph.offsets[u as usize] as usize;
            let eu = graph.offsets[u as usize + 1] as usize;
            for ei in su..eu {
                let v = graph.targets[ei];
                if comp_id[v as usize] == u32::MAX {
                    comp_id[v as usize] = cid;
                    queue.push_back(v);
                }
            }
            if let Some(incoming) = reverse.asym_incoming.get(&u) {
                for &(prev, _) in incoming {
                    if comp_id[prev as usize] == u32::MAX {
                        comp_id[prev as usize] = cid;
                        queue.push_back(prev);
                    }
                }
            }
        }

        largest = largest.max(size);
        comp_sizes.push(size);
    }

    (comp_id, comp_sizes, largest)
}

#[inline]
fn cell(lon: f32, lat: f32) -> (i32, i32) {
    (
        ((lon as f64) * GRID_SCALE).floor() as i32,
        ((lat as f64) * GRID_SCALE).floor() as i32,
    )
}
