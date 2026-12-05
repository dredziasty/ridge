use super::{DEFAULT_EDGE_SNAP_SECS, DEFAULT_MAX_GAP_SECS, match_timestamp_to_track};
use chrono::DateTime;

fn ts(secs: i64) -> DateTime<chrono::Utc> {
    DateTime::from_timestamp(secs, 0).expect("valid timestamp")
}

#[test]
fn interpolates_between_bracketing_track_points() {
    let coords = vec![[19.90_f32, 49.20], [19.94, 49.24]];
    let timestamps = vec![Some(1_000), Some(1_100)];

    let (lon, lat) = match_timestamp_to_track(
        ts(1_025),
        &coords,
        &timestamps,
        0,
        DEFAULT_MAX_GAP_SECS,
        DEFAULT_EDGE_SNAP_SECS,
    )
    .expect("should interpolate");

    assert!((lon - 19.91).abs() < 1e-4);
    assert!((lat - 49.21).abs() < 1e-4);
}

#[test]
fn snaps_within_edge_tolerance_and_rejects_far_outside() {
    let coords = vec![[19.90_f32, 49.20], [19.94, 49.24]];
    let timestamps = vec![Some(1_000), Some(1_100)];

    let snapped = match_timestamp_to_track(
        ts(850),
        &coords,
        &timestamps,
        0,
        DEFAULT_MAX_GAP_SECS,
        300,
    )
    .expect("within edge snap");
    assert!((snapped.0 - 19.90).abs() < 1e-5);

    let far = match_timestamp_to_track(ts(500), &coords, &timestamps, 0, DEFAULT_MAX_GAP_SECS, 300);
    assert!(far.is_none());
}

#[test]
fn rejects_large_time_gaps_and_applies_clock_offset() {
    let coords = vec![[19.90_f32, 49.20], [19.94, 49.24]];
    let timestamps = vec![Some(1_000), Some(5_000)];

    // 4000s gap exceeds 1800s max gap
    assert!(
        match_timestamp_to_track(ts(3_000), &coords, &timestamps, 0, 1800, 300).is_none()
    );

    // Clock offset +3600s shifts 1400 -> 5000 (exact match on second point)
    let matched = match_timestamp_to_track(ts(1_400), &coords, &timestamps, 3_600, 1800, 300)
        .expect("matched with offset");
    assert!((matched.0 - 19.94).abs() < 1e-5);
}
