use super::{
    DemService, DemSourceMode, DemSourceUsed,
    blend::merge_profile_samples,
    crs2180::is_point_in_poland,
    error::DemError,
    gugik_nmt::sample_points_gugik,
    terrarium::sample_points_terrarium,
};
use ridge_core::{routes::ElevationSample, routing::engine::haversine_m};
use std::collections::{HashMap, HashSet};

const SAMPLE_STEP_M: f64 = 25.0;
const PROFILE_BORDER_SMOOTH_RADIUS: usize = 2;

pub struct ElevationProfileResult {
    pub profile: Vec<ElevationSample>,
    pub source: DemSourceUsed,
}

pub fn ascent_m(profile: &[ElevationSample]) -> f64 {
    profile
        .windows(2)
        .map(|pair| (pair[1].elevation_m - pair[0].elevation_m).max(0.0))
        .sum()
}

pub fn descent_m(profile: &[ElevationSample]) -> f64 {
    profile
        .windows(2)
        .map(|pair| (pair[0].elevation_m - pair[1].elevation_m).max(0.0))
        .sum()
}

pub async fn profile_for(
    dem: &DemService,
    coordinates: &[[f32; 2]],
) -> Option<ElevationProfileResult> {
    profile_for_with_mode(dem, coordinates, None).await
}

pub async fn profile_for_with_mode(
    dem: &DemService,
    coordinates: &[[f32; 2]],
    source_override: Option<DemSourceMode>,
) -> Option<ElevationProfileResult> {
    let &first = coordinates.first()?;

    match sample_route(dem, first, coordinates, source_override).await {
        Ok(result) => Some(result),
        Err(error) => {
            tracing::warn!(error = %error, "Route elevation profile unavailable");
            None
        }
    }
}

async fn sample_route(
    dem: &DemService,
    first: [f32; 2],
    coordinates: &[[f32; 2]],
    source_override: Option<DemSourceMode>,
) -> Result<ElevationProfileResult, DemError> {
    let mut distances_m: Vec<f64> = Vec::new();
    let mut points: Vec<(f64, f64)> = Vec::new();

    let mut distance_m = 0.0;
    let first_lon = f64::from(first[0]);
    let first_lat = f64::from(first[1]);
    validate_lon_lat(first_lon, first_lat)?;
    distances_m.push(distance_m);
    points.push((first_lon, first_lat));

    for pair in coordinates.windows(2) {
        let start = pair[0];
        let end = pair[1];
        let length_m = f64::from(haversine_m(start, end));
        if length_m == 0.0 {
            continue;
        }

        let steps = (length_m / SAMPLE_STEP_M).ceil() as usize;
        let [lon_start, lat_start] = start.map(f64::from);
        let [lon_end, lat_end] = end.map(f64::from);

        for step in 1..=steps {
            let fraction = step as f64 / steps as f64;
            let lon = lon_start + (lon_end - lon_start) * fraction;
            let lat = lat_start + (lat_end - lat_start) * fraction;
            validate_lon_lat(lon, lat)?;
            distances_m.push(distance_m + length_m * fraction);
            points.push((lon, lat));
        }

        distance_m += length_m;
    }

    let mode = dem.effective_mode(source_override);
    let any_in_poland = points
        .iter()
        .any(|&(lon, lat)| is_point_in_poland(lon, lat));

    let (elevations, source) = if mode == DemSourceMode::Auto && any_in_poland {
        let gugik = sample_points_gugik(dem, &points).await;
        let missing_count = gugik.iter().filter(|v| v.is_none()).count();

        if missing_count == 0 {
            let elevs = gugik.into_iter().map(|v| v.unwrap()).collect();
            (elevs, DemSourceUsed::Gugik)
        } else {
            let mut terrarium_idx_set: HashSet<usize> = HashSet::with_capacity(missing_count + 16);
            let has_any_gugik = missing_count < gugik.len();
            for (i, val) in gugik.iter().enumerate() {
                if val.is_none() {
                    terrarium_idx_set.insert(i);
                    if has_any_gugik {
                        for offset in 1..=PROFILE_BORDER_SMOOTH_RADIUS {
                            if let Some(prev) = i.checked_sub(offset) {
                                terrarium_idx_set.insert(prev);
                            }
                            if i + offset < gugik.len() {
                                terrarium_idx_set.insert(i + offset);
                            }
                        }
                    }
                }
            }

            let mut terrarium_indices: Vec<usize> = terrarium_idx_set.into_iter().collect();
            terrarium_indices.sort_unstable();
            let terrarium_pts: Vec<(f64, f64)> =
                terrarium_indices.iter().map(|&i| points[i]).collect();

            let terrarium_vals = sample_points_terrarium(dem, &terrarium_pts).await?;
            let terrarium_by_idx: HashMap<usize, f64> = terrarium_indices
                .into_iter()
                .zip(terrarium_vals)
                .collect();

            merge_profile_samples(&gugik, &terrarium_by_idx, PROFILE_BORDER_SMOOTH_RADIUS)
        }
    } else {
        let elevs = sample_points_terrarium(dem, &points).await?;
        (elevs, DemSourceUsed::Terrarium)
    };

    let profile = distances_m
        .into_iter()
        .zip(elevations)
        .map(|(distance_m, elevation_m)| ElevationSample {
            distance_m,
            elevation_m,
        })
        .collect();

    Ok(ElevationProfileResult { profile, source })
}

fn validate_lon_lat(lon: f64, lat: f64) -> Result<(), DemError> {
    if !(-180.0..=180.0).contains(&lon) || !(-85.05112878..=85.05112878).contains(&lat) {
        return Err(DemError::InvalidInput("Point outside the DEM grid".into()));
    }
    Ok(())
}
