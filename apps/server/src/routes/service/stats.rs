use super::{
    mapper::{require_access, row_to_summary},
    stats_sections::{
        build_timeline, compute_records, compute_tag_stats, round1, round2, sanitize_non_negative,
    },
};
use crate::{
    realtime::{EventAudience, RealtimeHub, RouteChangeKind, RouteChangedEvent},
    routes::{
        dto::RouteSummary,
        error::RouteError,
        repo::{self, RouteStatRow},
        stats_dto::{RouteStatsQuery, RouteStatsResponseDto, StatsTotalsDto},
    },
};
use chrono::Datelike;
use sqlx::PgPool;
use std::collections::BTreeSet;
use uuid::Uuid;

const MIN_STATS_YEAR: i32 = 1970;
const MAX_STATS_YEAR: i32 = 2100;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StatsScope {
    All,
    Mine,
    Shared,
}

impl StatsScope {
    pub fn parse(raw: Option<&str>) -> Result<Self, RouteError> {
        match raw.map(str::trim).filter(|s| !s.is_empty()) {
            None | Some("all") => Ok(Self::All),
            Some("mine") => Ok(Self::Mine),
            Some("shared") => Ok(Self::Shared),
            Some(other) => Err(RouteError::InvalidInput(format!(
                "Invalid stats scope '{other}' (expected 'all', 'mine', or 'shared')"
            ))),
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::All => "all",
            Self::Mine => "mine",
            Self::Shared => "shared",
        }
    }

    fn matches_role(self, access_role: &str) -> bool {
        match self {
            Self::All => true,
            Self::Mine => access_role == "owner",
            Self::Shared => access_role != "owner",
        }
    }
}

pub async fn get_route_stats(
    db: &PgPool,
    user_id: Uuid,
    query: RouteStatsQuery,
) -> Result<RouteStatsResponseDto, RouteError> {
    let scope = StatsScope::parse(query.scope.as_deref())?;
    if let Some(year) = query.year
        && !(MIN_STATS_YEAR..=MAX_STATS_YEAR).contains(&year)
    {
        return Err(RouteError::InvalidInput(format!(
            "Invalid year {year} (expected {MIN_STATS_YEAR}..={MAX_STATS_YEAR})"
        )));
    }

    let rows = repo::find_user_route_stats(db, user_id).await?;
    Ok(aggregate_user_stats(&rows, scope, query.year))
}

pub async fn set_route_stats_exclusion(
    db: &PgPool,
    realtime: &RealtimeHub,
    route_id: Uuid,
    user_id: Uuid,
    exclude_from_stats: bool,
    origin_client_id: Option<&str>,
) -> Result<RouteSummary, RouteError> {
    require_access(db, route_id, user_id).await?;
    let row = repo::set_route_stats_exclusion(db, route_id, user_id, exclude_from_stats)
        .await?
        .ok_or(RouteError::NotFound("route_not_found"))?;
    let summary = row_to_summary(row);
    realtime.publish_excluding(
        EventAudience::Users(vec![user_id]),
        origin_client_id,
        &RouteChangedEvent::new(route_id, RouteChangeKind::StatsExclusion, user_id),
    );
    Ok(summary)
}

pub(crate) fn aggregate_user_stats(
    rows: &[RouteStatRow],
    scope: StatsScope,
    year_filter: Option<i32>,
) -> RouteStatsResponseDto {
    let included: Vec<&RouteStatRow> = rows.iter().filter(|r| !r.exclude_from_stats).collect();
    let has_shared_routes = included.iter().any(|r| r.access_role != "owner");

    let scoped: Vec<&RouteStatRow> = included
        .into_iter()
        .filter(|r| scope.matches_role(&r.access_role))
        .collect();

    let mut years_set = BTreeSet::new();
    let mut undated_count: i64 = 0;
    for row in &scoped {
        match row.trip_date {
            Some(date) => {
                years_set.insert(date.year());
            }
            None => undated_count += 1,
        }
    }
    let available_years: Vec<i32> = years_set.into_iter().rev().collect();

    let active: Vec<&RouteStatRow> = scoped
        .into_iter()
        .filter(|r| match year_filter {
            Some(y) => r.trip_date.is_some_and(|d| d.year() == y),
            None => true,
        })
        .collect();

    let totals = compute_totals(&active);
    let (timeline_granularity, timeline) = build_timeline(&active, year_filter);
    let records = compute_records(&active);
    let tags = compute_tag_stats(&active);

    RouteStatsResponseDto {
        scope: scope.as_str().to_string(),
        year: year_filter,
        has_shared_routes,
        available_years,
        undated_count,
        totals,
        timeline_granularity: timeline_granularity.to_string(),
        timeline,
        records,
        tags,
    }
}

fn compute_totals(rows: &[&RouteStatRow]) -> StatsTotalsDto {
    let mut owned_count: i64 = 0;
    let mut shared_count: i64 = 0;
    let mut total_distance_m = 0.0_f64;
    let mut total_ascent_m = 0.0_f64;
    let mut total_descent_m = 0.0_f64;
    let mut ascent_route_count: i64 = 0;
    let mut total_got_points: i64 = 0;
    let mut total_estimated_minutes: i64 = 0;

    for row in rows {
        if row.access_role == "owner" {
            owned_count += 1;
        } else {
            shared_count += 1;
        }

        let distance_m = sanitize_non_negative(row.distance_m);
        total_distance_m += distance_m;

        let (ascent_m, descent_m) = match row.ascent_m.filter(|v| v.is_finite()) {
            Some(a) => {
                ascent_route_count += 1;
                let a_pos = a.max(0.0);
                let d_pos = sanitize_non_negative(row.descent_m);
                total_ascent_m += a_pos;
                total_descent_m += d_pos;
                (a_pos, d_pos)
            }
            None => (0.0, 0.0),
        };

        total_got_points += estimate_got_points(distance_m, ascent_m);
        total_estimated_minutes += estimate_hiking_minutes(distance_m, ascent_m, descent_m);
    }

    let trip_count = rows.len() as i64;
    let total_distance_km = total_distance_m / 1000.0;
    let avg_distance_km = if trip_count > 0 {
        total_distance_km / trip_count as f64
    } else {
        0.0
    };
    let avg_ascent_m = if ascent_route_count > 0 {
        Some(round1(total_ascent_m / ascent_route_count as f64))
    } else {
        None
    };

    StatsTotalsDto {
        trip_count,
        owned_count,
        shared_count,
        total_distance_km: round2(total_distance_km),
        avg_distance_km: round2(avg_distance_km),
        total_ascent_m: round1(total_ascent_m),
        avg_ascent_m,
        total_descent_m: round1(total_descent_m),
        total_got_points,
        total_estimated_minutes,
    }
}

pub(crate) fn estimate_got_points(distance_m: f64, ascent_m: f64) -> i64 {
    let distance_km = sanitize_non_negative(distance_m) / 1000.0;
    let ascent = sanitize_non_negative(ascent_m);
    if distance_km <= 0.0 && ascent <= 0.0 {
        return 0;
    }
    ((distance_km + ascent / 100.0).round() as i64).max(1)
}

pub(crate) fn estimate_hiking_minutes(distance_m: f64, ascent_m: f64, descent_m: f64) -> i64 {
    let distance_km = sanitize_non_negative(distance_m) / 1000.0;
    let ascent = sanitize_non_negative(ascent_m);
    let descent = sanitize_non_negative(descent_m);
    if distance_km <= 0.0 && ascent <= 0.0 && descent <= 0.0 {
        return 0;
    }
    let hours = distance_km / 4.2 + ascent / 600.0 + descent / 2400.0;
    ((hours * 60.0).round() as i64).max(1)
}

#[cfg(test)]
#[path = "stats_tests.rs"]
mod tests;
