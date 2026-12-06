use crate::routes::{
    repo::RouteStatRow,
    stats_dto::{RouteRecordDto, RouteRecordsDto, TagStatDto, TimelineBucketDto},
};
use chrono::Datelike;
use std::collections::{BTreeMap, HashMap};

const STEEPEST_MIN_DISTANCE_M: f64 = 1000.0;

const MONTH_LABELS: [&str; 12] = [
    "Sty", "Lut", "Mar", "Kwi", "Maj", "Cze", "Lip", "Sie", "Wrz", "Paź", "Lis", "Gru",
];

pub(super) fn sanitize_non_negative(v: f64) -> f64 {
    if v.is_finite() && v > 0.0 { v } else { 0.0 }
}

pub(super) fn round1(v: f64) -> f64 {
    (v * 10.0).round() / 10.0
}

pub(super) fn round2(v: f64) -> f64 {
    (v * 100.0).round() / 100.0
}

pub(super) fn build_timeline(
    rows: &[&RouteStatRow],
    year_filter: Option<i32>,
) -> (&'static str, Vec<TimelineBucketDto>) {
    if let Some(year) = year_filter {
        let mut counts = [0_i64; 12];
        let mut dist_m = [0.0_f64; 12];
        let mut ascent = [0.0_f64; 12];

        for row in rows {
            let Some(date) = row.trip_date else {
                continue;
            };
            if date.year() != year {
                continue;
            }
            let idx = (date.month0() as usize).min(11);
            counts[idx] += 1;
            dist_m[idx] += sanitize_non_negative(row.distance_m);
            if let Some(a) = row.ascent_m.filter(|v| v.is_finite()) {
                ascent[idx] += a.max(0.0);
            }
        }

        let buckets = (0..12)
            .map(|idx| TimelineBucketDto {
                key: format!("{year}-{:02}", idx + 1),
                label: MONTH_LABELS[idx].to_string(),
                trip_count: counts[idx],
                distance_km: round2(dist_m[idx] / 1000.0),
                ascent_m: round1(ascent[idx]),
            })
            .collect();

        return ("month", buckets);
    }

    let mut by_year: BTreeMap<i32, (i64, f64, f64)> = BTreeMap::new();
    for row in rows {
        let Some(date) = row.trip_date else {
            continue;
        };
        let entry = by_year.entry(date.year()).or_insert((0, 0.0, 0.0));
        entry.0 += 1;
        entry.1 += sanitize_non_negative(row.distance_m);
        if let Some(a) = row.ascent_m.filter(|v| v.is_finite()) {
            entry.2 += a.max(0.0);
        }
    }

    let buckets = by_year
        .into_iter()
        .map(|(year, (count, dist_m, ascent_m))| TimelineBucketDto {
            key: year.to_string(),
            label: year.to_string(),
            trip_count: count,
            distance_km: round2(dist_m / 1000.0),
            ascent_m: round1(ascent_m),
        })
        .collect();

    ("year", buckets)
}

pub(super) fn compute_records(rows: &[&RouteStatRow]) -> RouteRecordsDto {
    let mut longest: Option<(&RouteStatRow, f64)> = None;
    let mut biggest_ascent: Option<(&RouteStatRow, f64)> = None;
    let mut highest_elev: Option<(&RouteStatRow, f64)> = None;
    let mut steepest: Option<(&RouteStatRow, f64)> = None;

    for &row in rows {
        let dist_m = sanitize_non_negative(row.distance_m);
        if dist_m > 0.0 {
            let dist_km = dist_m / 1000.0;
            if longest.is_none_or(|(_, best)| dist_km > best) {
                longest = Some((row, dist_km));
            }
        }

        if let Some(a) = row.ascent_m.filter(|v| v.is_finite() && *v > 0.0) {
            if biggest_ascent.is_none_or(|(_, best)| a > best) {
                biggest_ascent = Some((row, a));
            }
            if dist_m >= STEEPEST_MIN_DISTANCE_M {
                let rate_m_per_km = a / (dist_m / 1000.0);
                if steepest.is_none_or(|(_, best)| rate_m_per_km > best) {
                    steepest = Some((row, rate_m_per_km));
                }
            }
        }

        if let Some(elev) = row.max_elevation_m.filter(|v| v.is_finite())
            && highest_elev.is_none_or(|(_, best)| elev > best)
        {
            highest_elev = Some((row, elev));
        }
    }

    RouteRecordsDto {
        longest_distance: longest.map(|(r, v)| to_record_dto(r, round2(v))),
        biggest_ascent: biggest_ascent.map(|(r, v)| to_record_dto(r, round1(v))),
        highest_elevation: highest_elev.map(|(r, v)| to_record_dto(r, round1(v))),
        steepest_climb: steepest.map(|(r, v)| to_record_dto(r, round1(v))),
    }
}

fn to_record_dto(row: &RouteStatRow, value: f64) -> RouteRecordDto {
    RouteRecordDto {
        route_id: row.id.to_string(),
        route_name: row.name.clone(),
        trip_date: row.trip_date.map(|d| d.format("%Y-%m-%d").to_string()),
        value,
    }
}

pub(super) fn compute_tag_stats(rows: &[&RouteStatRow]) -> Vec<TagStatDto> {
    let mut acc: HashMap<&str, (i64, f64, f64)> = HashMap::new();
    for row in rows {
        let dist_m = sanitize_non_negative(row.distance_m);
        let ascent_m = row
            .ascent_m
            .filter(|v| v.is_finite())
            .map_or(0.0, |v| v.max(0.0));
        for tag in &row.tags {
            let trimmed = tag.trim();
            if trimmed.is_empty() {
                continue;
            }
            let entry = acc.entry(trimmed).or_insert((0, 0.0, 0.0));
            entry.0 += 1;
            entry.1 += dist_m;
            entry.2 += ascent_m;
        }
    }

    let mut out: Vec<TagStatDto> = acc
        .into_iter()
        .map(|(tag, (count, dist_m, ascent_m))| TagStatDto {
            tag: tag.to_string(),
            trip_count: count,
            distance_km: round2(dist_m / 1000.0),
            ascent_m: round1(ascent_m),
        })
        .collect();

    out.sort_by(|a, b| {
        b.distance_km
            .total_cmp(&a.distance_km)
            .then_with(|| b.trip_count.cmp(&a.trip_count))
            .then_with(|| a.tag.to_lowercase().cmp(&b.tag.to_lowercase()))
    });
    out
}
