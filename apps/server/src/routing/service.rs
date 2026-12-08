use super::error::RoutingError;
use crate::{
    dem::{DemService, DemSourceMode, DemSourceUsed, elevation},
    telemetry::metrics::record_route_calculation,
};
use ridge_core::{RidgeCore, routes::ElevationSample, routing::RouteOutput};
use std::time::Instant;
use tracing::{Instrument, info};

pub struct CalculatedRoute {
    pub route: RouteOutput,
    pub ascent_m: Option<f64>,
    pub elevation_profile: Option<Vec<ElevationSample>>,
    pub dem_source: Option<DemSourceUsed>,
}

#[tracing::instrument(name = "routing.calculate_route", skip(core, dem))]
pub async fn calculate_route(
    core: &RidgeCore,
    dem: &DemService,
    lon1: f32,
    lat1: f32,
    lon2: f32,
    lat2: f32,
) -> Result<CalculatedRoute, RoutingError> {
    let started = Instant::now();
    let route = match core
        .find_route(lon1, lat1, lon2, lat2)
        .instrument(tracing::info_span!("routing.find_route"))
        .await
    {
        Ok(route) => route,
        Err(err) => {
            record_route_calculation(started.elapsed().as_secs_f64(), "error");
            return Err(err.into());
        }
    };
    let route_ms = started.elapsed().as_millis();

    let elev_started = Instant::now();
    // Interactive route planning uses locally cached AWS Terrarium tiles for low-latency feedback;
    // persisting or explicitly refreshing a route computes the authoritative GUGiK NMT 1 m profile.
    let elev_result =
        elevation::profile_for_with_mode(dem, &route.coordinates, Some(DemSourceMode::Terrarium))
            .instrument(tracing::info_span!("routing.elevation_profile"))
            .await;
    let elev_ms = elev_started.elapsed().as_millis();

    let (elevation_profile, dem_source) = match elev_result {
        Some(res) => (Some(res.profile), Some(res.source)),
        None => (None, None),
    };
    let ascent_m = elevation_profile.as_deref().map(elevation::ascent_m);

    let elapsed = started.elapsed();
    record_route_calculation(elapsed.as_secs_f64(), "ok");

    info!(
        distance_km = route.distance_km,
        points = route.coordinates.len(),
        ?ascent_m,
        ?dem_source,
        route_ms,
        elev_ms,
        ms = elapsed.as_millis(),
        "Route calculated"
    );

    Ok(CalculatedRoute {
        route,
        ascent_m,
        elevation_profile,
        dem_source,
    })
}
