use super::{StatsScope, aggregate_user_stats, estimate_got_points, estimate_hiking_minutes};
use crate::routes::repo::RouteStatRow;
use chrono::NaiveDate;
use uuid::Uuid;

fn sample_row(
    name: &str,
    distance_m: f64,
    ascent_m: Option<f64>,
    descent_m: f64,
    max_elevation_m: Option<f64>,
    tags: &[&str],
    trip_date: Option<(i32, u32, u32)>,
    access_role: &str,
) -> RouteStatRow {
    RouteStatRow {
        id: Uuid::new_v4(),
        name: name.to_string(),
        distance_m,
        ascent_m,
        descent_m,
        max_elevation_m,
        tags: tags.iter().map(|t| (*t).to_string()).collect(),
        trip_date: trip_date.and_then(|(y, m, d)| NaiveDate::from_ymd_opt(y, m, d)),
        access_role: access_role.to_string(),
        exclude_from_stats: false,
    }
}

fn excluded(mut row: RouteStatRow) -> RouteStatRow {
    row.exclude_from_stats = true;
    row
}

#[test]
fn parses_valid_scopes_and_rejects_unknown_values() {
    assert_eq!(StatsScope::parse(None).unwrap(), StatsScope::All);
    assert_eq!(StatsScope::parse(Some("")).unwrap(), StatsScope::All);
    assert_eq!(StatsScope::parse(Some("all")).unwrap(), StatsScope::All);
    assert_eq!(StatsScope::parse(Some("mine")).unwrap(), StatsScope::Mine);
    assert_eq!(
        StatsScope::parse(Some("shared")).unwrap(),
        StatsScope::Shared
    );
    assert!(StatsScope::parse(Some("peers")).is_err());
}

#[test]
fn aggregates_empty_dataset_gracefully() {
    let res = aggregate_user_stats(&[], StatsScope::All, None);
    assert!(!res.has_shared_routes);
    assert_eq!(res.totals.trip_count, 0);
    assert_eq!(res.totals.total_distance_km, 0.0);
    assert_eq!(res.totals.avg_distance_km, 0.0);
    assert_eq!(res.totals.avg_ascent_m, None);
    assert_eq!(res.totals.total_got_points, 0);
    assert_eq!(res.totals.total_estimated_minutes, 0);
    assert_eq!(res.timeline_granularity, "year");
    assert!(res.timeline.is_empty());
    assert!(res.records.longest_distance.is_none());
    assert!(res.tags.is_empty());

    let monthly = aggregate_user_stats(&[], StatsScope::All, Some(2026));
    assert_eq!(monthly.timeline_granularity, "month");
    assert_eq!(monthly.timeline.len(), 12);
    assert_eq!(monthly.timeline[0].key, "2026-01");
    assert_eq!(monthly.timeline[11].key, "2026-12");
    assert!(monthly.timeline.iter().all(|b| b.trip_count == 0));
}

#[test]
fn filters_by_scope_and_year_with_accurate_totals_and_timeline() {
    let rows = vec![
        sample_row(
            "Rysy",
            22_000.0,
            Some(1450.0),
            1450.0,
            Some(2499.0),
            &["Tatry", "KGP"],
            Some((2026, 7, 14)),
            "owner",
        ),
        sample_row(
            "Babia Góra",
            14_500.0,
            Some(920.0),
            900.0,
            Some(1725.0),
            &["Beskidy", "KGP"],
            Some((2025, 9, 3)),
            "owner",
        ),
        sample_row(
            "Śnieżka wspólna",
            16_000.0,
            Some(800.0),
            800.0,
            Some(1603.0),
            &["Karkonosze", "KGP"],
            Some((2026, 7, 28)),
            "editor",
        ),
        sample_row(
            "Plan bez daty",
            8_000.0,
            None,
            0.0,
            None,
            &["Tatry"],
            None,
            "owner",
        ),
    ];

    let all_years = aggregate_user_stats(&rows, StatsScope::All, None);
    assert!(all_years.has_shared_routes);
    assert_eq!(all_years.available_years, vec![2026, 2025]);
    assert_eq!(all_years.undated_count, 1);
    assert_eq!(all_years.totals.trip_count, 4);
    assert_eq!(all_years.totals.owned_count, 3);
    assert_eq!(all_years.totals.shared_count, 1);
    assert_eq!(all_years.totals.total_distance_km, 60.5);
    assert_eq!(all_years.totals.total_ascent_m, 3170.0);
    // Average ascent excludes the route with ascent_m = None: (1450 + 920 + 800) / 3 = 1056.7
    assert_eq!(all_years.totals.avg_ascent_m, Some(1056.7));
    assert_eq!(
        all_years.records.highest_elevation.as_ref().unwrap().value,
        2499.0
    );
    assert_eq!(all_years.timeline_granularity, "year");
    assert_eq!(all_years.timeline.len(), 2);
    assert_eq!(all_years.timeline[0].key, "2025");
    assert_eq!(all_years.timeline[1].key, "2026");
    assert_eq!(all_years.timeline[1].trip_count, 2);
    assert_eq!(all_years.timeline[1].distance_km, 38.0);

    let y2026 = aggregate_user_stats(&rows, StatsScope::All, Some(2026));
    assert_eq!(y2026.totals.trip_count, 2);
    assert_eq!(y2026.totals.total_distance_km, 38.0);
    assert_eq!(y2026.timeline_granularity, "month");
    assert_eq!(y2026.timeline.len(), 12);
    // July is index 6
    assert_eq!(y2026.timeline[6].trip_count, 2);
    assert_eq!(y2026.timeline[6].distance_km, 38.0);
    assert_eq!(y2026.timeline[6].ascent_m, 2250.0);
    assert_eq!(y2026.timeline[0].trip_count, 0);

    let shared_only = aggregate_user_stats(&rows, StatsScope::Shared, None);
    assert_eq!(shared_only.totals.trip_count, 1);
    assert_eq!(shared_only.totals.shared_count, 1);
    assert_eq!(shared_only.available_years, vec![2026]);
    assert_eq!(shared_only.undated_count, 0);
}

#[test]
fn enforces_minimum_distance_guard_for_steepest_climb_and_sorts_tags() {
    let rows = vec![
        sample_row(
            "Tiny test",
            400.0,
            Some(200.0),
            0.0,
            Some(900.0),
            &["Test"],
            Some((2026, 5, 1)),
            "owner",
        ),
        sample_row(
            "Kasprowy ostro",
            5_000.0,
            Some(1000.0),
            100.0,
            Some(1987.0),
            &["Tatry"],
            Some((2026, 6, 1)),
            "owner",
        ),
        sample_row(
            "Długa dolina",
            25_000.0,
            Some(500.0),
            500.0,
            Some(1400.0),
            &["Beskidy"],
            Some((2026, 6, 10)),
            "owner",
        ),
    ];

    let res = aggregate_user_stats(&rows, StatsScope::All, None);
    assert_eq!(
        res.records.longest_distance.as_ref().unwrap().route_name,
        "Długa dolina"
    );
    assert_eq!(
        res.records.biggest_ascent.as_ref().unwrap().route_name,
        "Kasprowy ostro"
    );
    assert_eq!(
        res.records.highest_elevation.as_ref().unwrap().value,
        1987.0
    );
    // Tiny 400m route (500 m/km) must be ignored in favor of Kasprowy (200 m/km)
    let steepest = res.records.steepest_climb.as_ref().unwrap();
    assert_eq!(steepest.route_name, "Kasprowy ostro");
    assert_eq!(steepest.value, 200.0);

    // Tags sorted by distance_km DESC
    assert_eq!(res.tags[0].tag, "Beskidy");
    assert_eq!(res.tags[1].tag, "Tatry");
    assert_eq!(res.tags[2].tag, "Test");
}

#[test]
fn matches_frontend_got_and_naismith_formulas() {
    // 12.6 km, +600 m, -600 m -> 3h flat + 1h climb + 0.25h descent = 4.25h = 255 min
    assert_eq!(estimate_hiking_minutes(12_600.0, 600.0, 600.0), 255);
    // GOT: round(12.6 + 6.0) = 19
    assert_eq!(estimate_got_points(12_600.0, 600.0), 19);
    assert_eq!(estimate_got_points(0.0, 0.0), 0);
    assert_eq!(estimate_hiking_minutes(0.0, 0.0, 0.0), 0);
}

#[test]
fn excludes_marked_routes_from_all_stats_sections_and_shared_flag() {
    let rows = vec![
        sample_row(
            "Babia Góra",
            14_500.0,
            Some(920.0),
            900.0,
            Some(1725.0),
            &["Beskidy"],
            Some((2025, 9, 3)),
            "owner",
        ),
        excluded(sample_row(
            "Ultra test draft",
            50_000.0,
            Some(3200.0),
            3200.0,
            Some(2499.0),
            &["Tatry", "Draft"],
            Some((2026, 8, 10)),
            "owner",
        )),
        excluded(sample_row(
            "Undated excluded",
            10_000.0,
            Some(500.0),
            500.0,
            Some(1200.0),
            &["Draft"],
            None,
            "owner",
        )),
        excluded(sample_row(
            "Shared inspiration",
            30_000.0,
            Some(1800.0),
            1800.0,
            Some(2100.0),
            &["Karkonosze"],
            Some((2024, 6, 1)),
            "viewer",
        )),
    ];

    let all = aggregate_user_stats(&rows, StatsScope::All, None);
    assert!(!all.has_shared_routes);
    assert_eq!(all.available_years, vec![2025]);
    assert_eq!(all.undated_count, 0);
    assert_eq!(all.totals.trip_count, 1);
    assert_eq!(all.totals.owned_count, 1);
    assert_eq!(all.totals.shared_count, 0);
    assert_eq!(all.totals.total_distance_km, 14.5);
    assert_eq!(all.totals.total_ascent_m, 920.0);
    assert_eq!(all.totals.avg_ascent_m, Some(920.0));
    assert_eq!(all.timeline.len(), 1);
    assert_eq!(all.timeline[0].key, "2025");
    assert_eq!(
        all.records.longest_distance.as_ref().unwrap().route_name,
        "Babia Góra"
    );
    assert_eq!(
        all.records.highest_elevation.as_ref().unwrap().value,
        1725.0
    );
    assert_eq!(all.tags.len(), 1);
    assert_eq!(all.tags[0].tag, "Beskidy");

    let shared = aggregate_user_stats(&rows, StatsScope::Shared, None);
    assert_eq!(shared.totals.trip_count, 0);
    assert!(shared.available_years.is_empty());
    assert!(shared.records.longest_distance.is_none());
    assert!(shared.tags.is_empty());
}

#[test]
fn handles_all_routes_excluded_as_empty_stats() {
    let rows = vec![
        excluded(sample_row(
            "Planned route",
            12_000.0,
            Some(600.0),
            600.0,
            Some(1500.0),
            &["Tatry"],
            Some((2026, 7, 1)),
            "owner",
        )),
        excluded(sample_row(
            "Shared viewer route",
            15_000.0,
            Some(700.0),
            700.0,
            Some(1600.0),
            &["Beskidy"],
            None,
            "viewer",
        )),
    ];

    let res = aggregate_user_stats(&rows, StatsScope::All, None);
    assert!(!res.has_shared_routes);
    assert!(res.available_years.is_empty());
    assert_eq!(res.undated_count, 0);
    assert_eq!(res.totals.trip_count, 0);
    assert_eq!(res.totals.total_distance_km, 0.0);
    assert_eq!(res.totals.avg_ascent_m, None);
    assert!(res.timeline.is_empty());
    assert!(res.records.longest_distance.is_none());
    assert!(res.records.biggest_ascent.is_none());
    assert!(res.records.highest_elevation.is_none());
    assert!(res.records.steepest_climb.is_none());
    assert!(res.tags.is_empty());
}
