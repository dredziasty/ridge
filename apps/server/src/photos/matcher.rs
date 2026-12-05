use chrono::{DateTime, Utc};

pub const DEFAULT_MAX_GAP_SECS: i64 = 1800;
pub const DEFAULT_EDGE_SNAP_SECS: i64 = 300;

pub fn match_timestamp_to_track(
    taken_at: DateTime<Utc>,
    coords: &[[f32; 2]],
    timestamps: &[Option<i64>],
    time_offset_secs: i64,
    max_gap_secs: i64,
    edge_snap_secs: i64,
) -> Option<(f64, f64)> {
    if coords.len() != timestamps.len() || coords.is_empty() {
        return None;
    }

    let target = taken_at.timestamp().checked_add(time_offset_secs)?;
    let timed: Vec<(i64, [f32; 2])> = timestamps
        .iter()
        .zip(coords.iter())
        .filter_map(|(ts, &coord)| ts.map(|t| (t, coord)))
        .collect();

    if timed.is_empty() {
        return None;
    }

    let first = timed[0];
    if target < first.0 {
        return (first.0 - target <= edge_snap_secs)
            .then_some((f64::from(first.1[0]), f64::from(first.1[1])));
    }

    let last = *timed.last()?;
    if target > last.0 {
        return (target - last.0 <= edge_snap_secs)
            .then_some((f64::from(last.1[0]), f64::from(last.1[1])));
    }

    let mut prev = first;
    for &(ts, coord) in &timed {
        if ts == target {
            return Some((f64::from(coord[0]), f64::from(coord[1])));
        }
        if ts > target {
            if prev.0 <= target {
                let span = ts - prev.0;
                if span <= 0 || span > max_gap_secs {
                    return None;
                }
                let frac = (target - prev.0) as f64 / span as f64;
                let lon = f64::from(prev.1[0]) + (f64::from(coord[0]) - f64::from(prev.1[0])) * frac;
                let lat = f64::from(prev.1[1]) + (f64::from(coord[1]) - f64::from(prev.1[1])) * frac;
                return Some((lon, lat));
            }
            return None;
        }
        prev = (ts, coord);
    }

    None
}

#[cfg(test)]
#[path = "matcher_tests.rs"]
mod tests;
