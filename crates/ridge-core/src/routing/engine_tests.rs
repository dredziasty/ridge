use super::{RoutingEngine, RoutingError, TrailGraph, haversine_m};
use crate::routing::search::QueryMetric;

fn build_graph(coords: Vec<[f32; 2]>, edges: &[(u32, u32, f32, bool)]) -> TrailGraph {
    let mut adj: Vec<Vec<(u32, f32)>> = vec![Vec::new(); coords.len()];
    for &(u, v, mult, oneway) in edges {
        let w = haversine_m(coords[u as usize], coords[v as usize]) * mult;
        adj[u as usize].push((v, w));
        if !oneway {
            adj[v as usize].push((u, w));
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

    TrailGraph {
        coords,
        offsets,
        targets,
        weights,
    }
}

#[test]
fn heuristic_is_strictly_admissible_across_poland() {
    let samples = [
        ([19.9803_f32, 49.2695], [20.0881_f32, 49.1795]),
        ([14.5528, 53.4285], [22.6480, 49.1040]),
        ([15.7397, 50.7775], [21.0122, 52.2297]),
        ([19.9370, 50.0619], [19.9850, 50.0619]),
        ([20.0, 49.0], [20.0, 54.8]),
        ([10.0, 0.0], [160.0, 50.0]),
    ];

    for (a, b) in samples {
        let exact = haversine_m(a, b);
        let metric = QueryMetric::new(a, b);
        let lb = metric.dist_lb_m(a, b);
        assert!(
            lb <= exact + 1e-3,
            "heuristic {lb} exceeded exact haversine {exact} for {a:?} -> {b:?}"
        );
        if exact > 100.0 {
            assert!(
                lb >= exact * 0.85,
                "heuristic {lb} too loose vs {exact} for {a:?} -> {b:?}"
            );
        }
    }
}

#[test]
fn finds_optimal_weighted_path_preferring_marked_trail() {
    // 0 -> 2 direct non-trail (6x penalty) vs 0 -> 1 -> 2 marked trail (1x)
    let coords = vec![
        [20.000, 49.250], // 0: start
        [20.005, 49.255], // 1: trail bend
        [20.010, 49.250], // 2: goal
    ];
    let graph = build_graph(
        coords.clone(),
        &[
            (0, 2, 6.0, false),
            (0, 1, 1.0, false),
            (1, 2, 1.0, false),
        ],
    );
    let engine = RoutingEngine::from_graph(graph);

    let route = engine.find_route(20.000, 49.250, 20.010, 49.250).unwrap();
    assert_eq!(route.coordinates, vec![coords[0], coords[1], coords[2]]);
    assert!(route.distance_km > 0.0);
}

#[test]
fn respects_oneway_edges_in_both_directions() {
    // 0 -> 1 -> 2 is one-way only; 2 -> 3 -> 0 is one-way return loop.
    let coords = vec![
        [20.000, 49.250], // 0
        [20.005, 49.252], // 1
        [20.010, 49.250], // 2
        [20.005, 49.245], // 3
    ];
    let graph = build_graph(
        coords.clone(),
        &[
            (0, 1, 1.0, true),
            (1, 2, 1.0, true),
            (2, 3, 1.0, true),
            (3, 0, 1.0, true),
        ],
    );
    let engine = RoutingEngine::from_graph(graph);

    let forward = engine.find_route(20.000, 49.250, 20.010, 49.250).unwrap();
    assert_eq!(forward.coordinates, vec![coords[0], coords[1], coords[2]]);

    let backward = engine.find_route(20.010, 49.250, 20.000, 49.250).unwrap();
    assert_eq!(backward.coordinates, vec![coords[2], coords[3], coords[0]]);
}

#[test]
fn oneway_dead_end_returns_no_connection() {
    // 0 -> 1 -> 2 strictly one-way, no way back from 2 to 0.
    let coords = vec![
        [20.000, 49.250],
        [20.005, 49.250],
        [20.010, 49.250],
    ];
    let graph = build_graph(coords, &[(0, 1, 1.0, true), (1, 2, 1.0, true)]);
    let engine = RoutingEngine::from_graph(graph);

    assert!(engine.find_route(20.000, 49.250, 20.010, 49.250).is_ok());
    let err = engine.find_route(20.010, 49.250, 20.000, 49.250);
    assert!(matches!(err, Err(RoutingError::NoConnection)));
}

#[test]
fn component_aware_snapping_recovers_from_nearby_isolated_fragment() {
    // Main trail: 0 - 1 - 2; isolated 2-node driveway: 3 - 4 right next to 2.
    let coords = vec![
        [20.0000, 49.2500], // 0 (main)
        [20.0100, 49.2500], // 1 (main)
        [20.0200, 49.2500], // 2 (main)
        [20.0203, 49.2503], // 3 (isolated island closer to click)
        [20.0205, 49.2505], // 4 (isolated island)
    ];
    let graph = build_graph(
        coords.clone(),
        &[
            (0, 1, 1.0, false),
            (1, 2, 1.0, false),
            (3, 4, 1.0, false),
        ],
    );
    let engine = RoutingEngine::from_graph(graph);

    // Click near node 3 (isolated), expecting fallback snap to main-component node 2.
    let route = engine.find_route(20.0000, 49.2500, 20.0204, 49.2504).unwrap();
    assert_eq!(route.coordinates, vec![coords[0], coords[1], coords[2]]);
}

#[test]
fn truly_disconnected_regions_return_no_connection() {
    // Two separate components > 10 km apart (outside snap radius of each other).
    let coords = vec![
        [20.000, 49.250],
        [20.005, 49.250],
        [20.200, 49.250],
        [20.205, 49.250],
    ];
    let graph = build_graph(coords, &[(0, 1, 1.0, false), (2, 3, 1.0, false)]);
    let engine = RoutingEngine::from_graph(graph);

    let err = engine.find_route(20.000, 49.250, 20.200, 49.250);
    assert!(matches!(err, Err(RoutingError::NoConnection)));
}

#[test]
fn budget_exceeded_terminates_cleanly_on_long_chain() {
    // 40-node linear chain (~0.001 deg step) requiring ~40 expansions end-to-end.
    let n: u32 = 40;
    let coords: Vec<[f32; 2]> = (0..n).map(|i| [20.0 + i as f32 * 0.001, 49.25]).collect();
    let edges: Vec<(u32, u32, f32, bool)> = (0..n - 1).map(|i| (i, i + 1, 1.0, false)).collect();
    let graph = build_graph(coords.clone(), &edges);
    let engine = RoutingEngine::from_graph(graph);

    let start = coords[0];
    let goal = coords[(n - 1) as usize];

    let err = engine.find_route_with_budget(start[0], start[1], goal[0], goal[1], 5);
    assert!(matches!(
        err,
        Err(RoutingError::SearchBudgetExceeded {
            max_expanded_nodes: 5
        })
    ));

    let ok = engine
        .find_route_with_budget(start[0], start[1], goal[0], goal[1], 100)
        .unwrap();
    assert_eq!(ok.coordinates.len(), n as usize);
    assert_eq!(ok.coordinates.first(), Some(&start));
    assert_eq!(ok.coordinates.last(), Some(&goal));
}

#[test]
fn budget_zero_fails_for_distinct_nodes_and_succeeds_for_same_node() {
    let coords = vec![[20.000, 49.250], [20.005, 49.250]];
    let graph = build_graph(coords, &[(0, 1, 1.0, false)]);
    let engine = RoutingEngine::from_graph(graph);

    let same = engine
        .find_route_with_budget(20.000, 49.250, 20.000, 49.250, 0)
        .unwrap();
    assert_eq!(same.distance_km, 0.0);

    let err = engine.find_route_with_budget(20.000, 49.250, 20.005, 49.250, 0);
    assert!(matches!(
        err,
        Err(RoutingError::SearchBudgetExceeded {
            max_expanded_nodes: 0
        })
    ));
}

#[test]
fn budget_exceeded_on_large_oneway_unreachable_search() {
    // Two 15-node chains connected only by a reverse one-way bridge (15 -> 0), so both
    // endpoints share an undirected component (passing component-aware snapping), yet no
    // directed path exists from 0 to 29. A small budget must terminate cleanly instead of
    // exhausting the entire graph.
    let half: u32 = 15;
    let total = half * 2;
    let coords: Vec<[f32; 2]> = (0..total)
        .map(|i| [20.0 + i as f32 * 0.0005, 49.25])
        .collect();
    let mut edges = Vec::new();
    for i in 0..half - 1 {
        edges.push((i, i + 1, 1.0, false));
    }
    for i in half..total - 1 {
        edges.push((i, i + 1, 1.0, false));
    }
    // One-way bridge from second chain back to first (no forward crossing 0 -> 29).
    edges.push((half, half - 1, 1.0, true));

    let graph = build_graph(coords.clone(), &edges);
    let engine = RoutingEngine::from_graph(graph);

    let err = engine.find_route_with_budget(
        coords[0][0],
        coords[0][1],
        coords[(total - 1) as usize][0],
        coords[(total - 1) as usize][1],
        4,
    );
    assert!(matches!(
        err,
        Err(RoutingError::SearchBudgetExceeded {
            max_expanded_nodes: 4
        })
    ));

    // With sufficient budget, the same query finishes cleanly with NoConnection.
    let no_conn = engine.find_route_with_budget(
        coords[0][0],
        coords[0][1],
        coords[(total - 1) as usize][0],
        coords[(total - 1) as usize][1],
        100,
    );
    assert!(matches!(no_conn, Err(RoutingError::NoConnection)));
}
