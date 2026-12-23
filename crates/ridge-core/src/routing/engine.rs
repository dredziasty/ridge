use super::graph_index::{ReverseOverrides, SpatialIndex};
use super::search::{bidirectional_astar, bidirectional_astar_with_budget};
use std::time::Instant;
use tracing::info;

pub use super::types::{RouteOutput, RoutingError, TrailGraph, haversine_m};

pub struct RoutingEngine {
    graph: TrailGraph,
    reverse: ReverseOverrides,
    index: SpatialIndex,
}

impl RoutingEngine {
    pub fn from_graph(graph: TrailGraph) -> Self {
        let reverse = ReverseOverrides::build(&graph);
        let index = SpatialIndex::build(&graph, &reverse);
        Self {
            graph,
            reverse,
            index,
        }
    }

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

        info!(nodes = graph.coords.len(), "Building spatial and connectivity index...");
        let engine = Self::from_graph(graph);

        info!(
            elapsed_s = format_args!("{:.2}", t0.elapsed().as_secs_f32()),
            cells = engine.index.cell_count(),
            components = engine.index.component_count(),
            oneway_edges = engine.reverse.asym_forward_edges.len(),
            "Routing engine ready"
        );

        Ok(engine)
    }

    pub fn find_route(
        &self,
        lon1: f32,
        lat1: f32,
        lon2: f32,
        lat2: f32,
    ) -> Result<RouteOutput, RoutingError> {
        let (start, goal) = self.index.snap_pair(&self.graph.coords, lon1, lat1, lon2, lat2)?;

        if start == goal {
            return Ok(RouteOutput {
                coordinates: vec![self.graph.coords[start as usize]],
                distance_km: 0.0,
            });
        }

        bidirectional_astar(&self.graph, &self.reverse, start, goal)
    }

    pub fn find_route_with_budget(
        &self,
        lon1: f32,
        lat1: f32,
        lon2: f32,
        lat2: f32,
        max_expanded_nodes: usize,
    ) -> Result<RouteOutput, RoutingError> {
        let (start, goal) = self.index.snap_pair(&self.graph.coords, lon1, lat1, lon2, lat2)?;

        if start == goal {
            return Ok(RouteOutput {
                coordinates: vec![self.graph.coords[start as usize]],
                distance_km: 0.0,
            });
        }

        bidirectional_astar_with_budget(&self.graph, &self.reverse, start, goal, max_expanded_nodes)
    }
}

#[cfg(test)]
#[path = "engine_tests.rs"]
mod tests;
