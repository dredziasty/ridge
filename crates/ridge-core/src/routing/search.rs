use super::graph_index::ReverseOverrides;
use super::types::{
    FastU32BuildHasher, FastU32Map, RouteOutput, RoutingError, TrailGraph, haversine_m,
};
use std::cmp::Ordering;
use std::collections::{BinaryHeap, HashMap};

/// Conservative meters-per-degree factor strictly below the true 111,194.9 m/deg
/// so the fixed-plane Euclidean heuristic stays both admissible and consistent.
const CONSERVATIVE_M_PER_DEG: f32 = 110_500.0;
const DEG_TO_RAD: f32 = std::f32::consts::PI / 180.0;
const LAT_SAFETY_MARGIN_DEG: f32 = 3.0;
const FAST_HEURISTIC_MAX_DLON_DEG: f32 = 20.0;

/// Default hard cap on expanded nodes per Bidirectional A* query so adversarial
/// cross-country or high-detour queries cannot stall worker threads.
pub const DEFAULT_MAX_EXPANDED_NODES: usize = 500_000;

#[derive(Copy, Clone)]
struct HeapEntry {
    key: f32,
    g_cost: f32,
    node: u32,
}

impl Eq for HeapEntry {}

impl PartialEq for HeapEntry {
    fn eq(&self, other: &Self) -> bool {
        self.key.to_bits() == other.key.to_bits()
            && self.g_cost.to_bits() == other.g_cost.to_bits()
            && self.node == other.node
    }
}

impl Ord for HeapEntry {
    fn cmp(&self, other: &Self) -> Ordering {
        other
            .key
            .total_cmp(&self.key)
            .then_with(|| other.g_cost.total_cmp(&self.g_cost))
            .then_with(|| other.node.cmp(&self.node))
    }
}

impl PartialOrd for HeapEntry {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

#[derive(Copy, Clone)]
struct NodeState {
    g_cost: f32,
    parent: u32,
}

/// Fixed-plane Euclidean lower bound metric for a single `(start, goal)` query.
/// Being a true 2D Euclidean metric guarantees triangle inequality (consistency)
/// required by the consistent-potential bidirectional A* stopping criterion.
#[derive(Copy, Clone)]
pub(crate) struct QueryMetric {
    start_coord: [f32; 2],
    goal_coord: [f32; 2],
    lon_scale_m: f32,
    use_haversine: bool,
}

impl QueryMetric {
    pub(crate) fn new(start_coord: [f32; 2], goal_coord: [f32; 2]) -> Self {
        let dlon = (goal_coord[0] - start_coord[0]).abs();
        let max_abs_lat = (start_coord[1].abs().max(goal_coord[1].abs()) + LAT_SAFETY_MARGIN_DEG)
            .min(89.0);
        let lon_scale_m = (max_abs_lat * DEG_TO_RAD).cos() * CONSERVATIVE_M_PER_DEG;
        Self {
            start_coord,
            goal_coord,
            lon_scale_m,
            use_haversine: dlon > FAST_HEURISTIC_MAX_DLON_DEG,
        }
    }

    #[inline]
    pub(crate) fn dist_lb_m(&self, a: [f32; 2], b: [f32; 2]) -> f32 {
        if self.use_haversine {
            return haversine_m(a, b);
        }
        let dx = (b[0] - a[0]) * self.lon_scale_m;
        let dy = (b[1] - a[1]) * CONSERVATIVE_M_PER_DEG;
        (dx * dx + dy * dy).sqrt()
    }

    /// Consistent average potential `pi_f(u) = (h(u, goal) - h(start, u)) / 2`.
    #[inline]
    fn forward_potential(&self, coord: [f32; 2]) -> f32 {
        0.5 * (self.dist_lb_m(coord, self.goal_coord) - self.dist_lb_m(self.start_coord, coord))
    }

    /// Opposite potential `pi_b(u) = -pi_f(u)` so `pi_f(u) + pi_b(u) == 0`.
    #[inline]
    fn backward_potential(&self, coord: [f32; 2]) -> f32 {
        -self.forward_potential(coord)
    }
}

struct Frontier {
    state: FastU32Map<NodeState>,
    heap: BinaryHeap<HeapEntry>,
    is_forward: bool,
}

impl Frontier {
    fn new(origin: u32, origin_coord: [f32; 2], metric: &QueryMetric, is_forward: bool) -> Self {
        let mut state = HashMap::with_capacity_and_hasher(1024, FastU32BuildHasher);
        let mut heap = BinaryHeap::with_capacity(1024);
        state.insert(
            origin,
            NodeState {
                g_cost: 0.0,
                parent: origin,
            },
        );
        let pi = if is_forward {
            metric.forward_potential(origin_coord)
        } else {
            metric.backward_potential(origin_coord)
        };
        heap.push(HeapEntry {
            key: pi,
            g_cost: 0.0,
            node: origin,
        });
        Self {
            state,
            heap,
            is_forward,
        }
    }

    #[inline]
    fn peek_valid_key(&mut self) -> Option<f32> {
        while let Some(&entry) = self.heap.peek() {
            let best_g = self.state.get(&entry.node).map_or(f32::INFINITY, |s| s.g_cost);
            if entry.g_cost <= best_g {
                return Some(entry.key);
            }
            self.heap.pop();
        }
        None
    }

    #[inline]
    fn pop_valid(&mut self) -> Option<HeapEntry> {
        while let Some(entry) = self.heap.pop() {
            let best_g = self.state.get(&entry.node).map_or(f32::INFINITY, |s| s.g_cost);
            if entry.g_cost <= best_g {
                return Some(entry);
            }
        }
        None
    }

    #[inline]
    fn relax(
        &mut self,
        neighbor: u32,
        from: u32,
        tentative_g: f32,
        coords: &[[f32; 2]],
        metric: &QueryMetric,
        other: &FastU32Map<NodeState>,
        best: &mut BestMatch,
    ) {
        let prev_g = self.state.get(&neighbor).map_or(f32::INFINITY, |s| s.g_cost);
        if tentative_g >= prev_g {
            return;
        }

        self.state.insert(
            neighbor,
            NodeState {
                g_cost: tentative_g,
                parent: from,
            },
        );

        if let Some(other_node) = other.get(&neighbor) {
            let total = tentative_g + other_node.g_cost;
            if total < best.cost {
                best.cost = total;
                best.meet_node = Some(neighbor);
            }
        }

        let coord = coords[neighbor as usize];
        let pi = if self.is_forward {
            metric.forward_potential(coord)
        } else {
            metric.backward_potential(coord)
        };
        self.heap.push(HeapEntry {
            key: tentative_g + pi,
            g_cost: tentative_g,
            node: neighbor,
        });
    }
}

struct BestMatch {
    cost: f32,
    meet_node: Option<u32>,
}

/// Exact directed Bidirectional A* with consistent average potentials over `TrailGraph`,
/// enforcing the default expanded-node work budget.
pub(crate) fn bidirectional_astar(
    graph: &TrailGraph,
    reverse: &ReverseOverrides,
    start: u32,
    goal: u32,
) -> Result<RouteOutput, RoutingError> {
    bidirectional_astar_with_budget(graph, reverse, start, goal, DEFAULT_MAX_EXPANDED_NODES)
}

/// Exact directed Bidirectional A* with an explicit expanded-node budget.
pub(crate) fn bidirectional_astar_with_budget(
    graph: &TrailGraph,
    reverse: &ReverseOverrides,
    start: u32,
    goal: u32,
    max_expanded_nodes: usize,
) -> Result<RouteOutput, RoutingError> {
    let start_coord = graph.coords[start as usize];
    let goal_coord = graph.coords[goal as usize];
    let metric = QueryMetric::new(start_coord, goal_coord);

    let mut fwd = Frontier::new(start, start_coord, &metric, true);
    let mut bwd = Frontier::new(goal, goal_coord, &metric, false);
    let mut best = BestMatch {
        cost: f32::INFINITY,
        meet_node: None,
    };
    let mut expanded_nodes: usize = 0;

    loop {
        let (Some(top_f), Some(top_b)) = (fwd.peek_valid_key(), bwd.peek_valid_key()) else {
            break;
        };
        // Consistent-potential stopping condition: since pi_f(u) + pi_b(u) == 0,
        // no path passing through unsettled nodes can beat top_f + top_b.
        if top_f + top_b >= best.cost {
            break;
        }
        if expanded_nodes >= max_expanded_nodes {
            return Err(RoutingError::SearchBudgetExceeded { max_expanded_nodes });
        }

        // Expand the smaller frontier to quickly exhaust dead-ends or one-way traps.
        if fwd.heap.len() <= bwd.heap.len() {
            let Some(entry) = fwd.pop_valid() else {
                break;
            };
            expanded_nodes += 1;
            let start_edge = graph.offsets[entry.node as usize] as usize;
            let end_edge = graph.offsets[entry.node as usize + 1] as usize;
            for edge_idx in start_edge..end_edge {
                let next = graph.targets[edge_idx];
                let tentative_g = entry.g_cost + graph.weights[edge_idx];
                fwd.relax(
                    next,
                    entry.node,
                    tentative_g,
                    &graph.coords,
                    &metric,
                    &bwd.state,
                    &mut best,
                );
            }
        } else {
            let Some(entry) = bwd.pop_valid() else {
                break;
            };
            expanded_nodes += 1;
            let start_edge = graph.offsets[entry.node as usize] as usize;
            let end_edge = graph.offsets[entry.node as usize + 1] as usize;
            for edge_idx in start_edge..end_edge {
                if !reverse.is_symmetric_edge(edge_idx as u32) {
                    continue;
                }
                let prev = graph.targets[edge_idx];
                let tentative_g = entry.g_cost + graph.weights[edge_idx];
                bwd.relax(
                    prev,
                    entry.node,
                    tentative_g,
                    &graph.coords,
                    &metric,
                    &fwd.state,
                    &mut best,
                );
            }
            if let Some(extra) = reverse.asym_incoming.get(&entry.node) {
                for &(prev, weight) in extra {
                    let tentative_g = entry.g_cost + weight;
                    bwd.relax(
                        prev,
                        entry.node,
                        tentative_g,
                        &graph.coords,
                        &metric,
                        &fwd.state,
                        &mut best,
                    );
                }
            }
        }
    }

    let Some(meet) = best.meet_node else {
        return Err(RoutingError::NoConnection);
    };

    let coordinates = reconstruct_path(&graph.coords, start, goal, meet, &fwd.state, &bwd.state);
    let real_distance_m: f32 = coordinates
        .windows(2)
        .map(|w| haversine_m(w[0], w[1]))
        .sum();

    Ok(RouteOutput {
        coordinates,
        distance_km: real_distance_m / 1000.0,
    })
}

fn reconstruct_path(
    coords: &[[f32; 2]],
    start: u32,
    goal: u32,
    meet: u32,
    fwd_state: &FastU32Map<NodeState>,
    bwd_state: &FastU32Map<NodeState>,
) -> Vec<[f32; 2]> {
    let mut prefix = Vec::new();
    let mut curr = meet;
    prefix.push(coords[curr as usize]);
    while curr != start {
        let Some(state) = fwd_state.get(&curr) else {
            break;
        };
        if state.parent == curr {
            break;
        }
        curr = state.parent;
        prefix.push(coords[curr as usize]);
    }
    prefix.reverse();

    let mut curr = meet;
    while curr != goal {
        let Some(state) = bwd_state.get(&curr) else {
            break;
        };
        if state.parent == curr {
            break;
        }
        curr = state.parent;
        prefix.push(coords[curr as usize]);
    }

    prefix
}
