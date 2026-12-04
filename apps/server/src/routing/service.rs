use super::error::RoutingError;
use crate::dem::{DemService, DemSourceUsed, elevation};
use ridge_core::{RidgeCore, routes::ElevationSample, routing::RouteOutput};
use std::time::Instant;
use tracing::info;

pub struct CalculatedRoute {
    pub route: RouteOutput,
    pub ascent_m: Option<f64>,
    pub elevation_profile: Option<Vec<ElevationSample>>,
    pub dem_source: Option<DemSourceUsed>,
}

pub async fn calculate_route(
    core: &RidgeCore,
    dem: &DemService,
    lon1: f32,
    lat1: f32,
    lon2: f32,
    lat2: f32,
) -> Result<CalculatedRoute, RoutingError> {
    let started = Instant::now();
    let route = core.find_route(lon1, lat1, lon2, lat2).await?;
    let elev_result = elevation::profile_for(dem, &route.coordinates).await;
    let (elevation_profile, dem_source) = match elev_result {
        Some(res) => (Some(res.profile), Some(res.source)),
        None => (None, None),
    };
    let ascent_m = elevation_profile.as_deref().map(elevation::ascent_m);

    info!(
        distance_km = route.distance_km,
        points = route.coordinates.len(),
        ?ascent_m,
        ?dem_source,
        ms = started.elapsed().as_millis(),
        "Route calculated"
    );

    Ok(CalculatedRoute {
        route,
        ascent_m,
        elevation_profile,
        dem_source,
    })
}
