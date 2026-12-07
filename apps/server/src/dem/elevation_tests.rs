use super::{SAMPLE_STEP_M, resample_route_points};
use ridge_core::routing::engine::haversine_m;

#[test]
fn resamples_dense_osm_polyline_by_arc_length_not_vertex_count() {
    // 100 dense vertices spaced ~10 m apart (~1,000 m total).
    let base_lon = 20.0_f32;
    let base_lat = 49.25_f32;
    let step_lat = 0.00009_f32; // ~10.0 m per vertex
    let coords: Vec<[f32; 2]> = (0..=100)
        .map(|i| [base_lon, base_lat + i as f32 * step_lat])
        .collect();

    let total_m: f64 = coords
        .windows(2)
        .map(|w| f64::from(haversine_m(w[0], w[1])))
        .sum();
    let (distances, points) = resample_route_points(&coords, SAMPLE_STEP_M).unwrap();

    let expected_count = (total_m / SAMPLE_STEP_M).ceil() as usize + 1;
    assert_eq!(distances.len(), points.len());
    assert!(
        (distances.len() as isize - expected_count as isize).abs() <= 1,
        "expected ~{expected_count} samples for {total_m:.1}m dense route, got {}",
        distances.len()
    );
    assert_eq!(distances.first().copied(), Some(0.0));
    assert!((distances.last().copied().unwrap() - total_m).abs() < 1e-3);
    assert_eq!(points.first().copied(), Some((f64::from(base_lon), f64::from(base_lat))));
    let last = coords.last().unwrap();
    assert_eq!(points.last().copied(), Some((f64::from(last[0]), f64::from(last[1]))));
    assert!(distances.windows(2).all(|w| w[1] > w[0]));
}

#[test]
fn resamples_sparse_long_segment_at_uniform_steps() {
    let start = [20.0_f32, 49.25_f32];
    let end = [20.0_f32, 49.251_f32]; // ~111 m
    let total_m = f64::from(haversine_m(start, end));

    let (distances, points) = resample_route_points(&[start, end], SAMPLE_STEP_M).unwrap();
    assert_eq!(distances.len(), points.len());
    assert_eq!(distances[0], 0.0);
    assert_eq!(distances[1], 25.0);
    assert_eq!(distances[2], 50.0);
    assert_eq!(distances[3], 75.0);
    assert_eq!(distances[4], 100.0);
    assert!((distances[5] - total_m).abs() < 1e-3);
    assert_eq!(distances.len(), 6);
}

#[test]
fn handles_short_segment_and_duplicate_vertices() {
    let a = [20.0_f32, 49.25_f32];
    let b = [20.0_f32, 49.25008_f32]; // ~8.9 m
    let (distances, points) = resample_route_points(&[a, a, b, b], SAMPLE_STEP_M).unwrap();
    assert_eq!(distances.len(), 2);
    assert_eq!(points.len(), 2);
    assert_eq!(distances[0], 0.0);
    assert!((distances[1] - f64::from(haversine_m(a, b))).abs() < 1e-3);
}

#[test]
fn rejects_out_of_bounds_coordinates() {
    let err = resample_route_points(&[[20.0, 49.25], [20.0, 89.0]], SAMPLE_STEP_M);
    assert!(err.is_err());
}
