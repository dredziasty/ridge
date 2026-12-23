use crate::dem::DemSourceUsed;
use ridge_core::{routes::ElevationSample, routing::RouteOutput};
use serde::{Deserialize, Serialize};

#[derive(Deserialize)]
pub struct RouteQueryDto {
    pub lon1: f32,
    pub lat1: f32,
    pub lon2: f32,
    pub lat2: f32,
}

#[derive(Serialize)]
pub struct ElevationSampleDto {
    pub distance_m: f64,
    pub elevation_m: f64,
}

impl From<ElevationSample> for ElevationSampleDto {
    fn from(s: ElevationSample) -> Self {
        Self {
            distance_m: s.distance_m,
            elevation_m: s.elevation_m,
        }
    }
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum DemSourceDto {
    Gugik,
    Hybrid,
    Terrarium,
}

impl From<DemSourceUsed> for DemSourceDto {
    fn from(s: DemSourceUsed) -> Self {
        match s {
            DemSourceUsed::Gugik => Self::Gugik,
            DemSourceUsed::Hybrid => Self::Hybrid,
            DemSourceUsed::Terrarium => Self::Terrarium,
        }
    }
}

#[derive(Serialize)]
pub struct RouteResponseDto {
    pub coordinates: Vec<[f32; 2]>,
    pub distance_km: f32,
    pub ascent_m: Option<f64>,
    pub elevation_profile: Option<Vec<ElevationSampleDto>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub dem_source: Option<DemSourceDto>,
}

impl RouteResponseDto {
    pub fn from_parts(
        route: RouteOutput,
        ascent_m: Option<f64>,
        elevation_profile: Option<Vec<ElevationSample>>,
        dem_source: Option<DemSourceUsed>,
    ) -> Self {
        Self {
            coordinates: route.coordinates,
            distance_km: route.distance_km,
            ascent_m,
            elevation_profile: elevation_profile
                .map(|p| p.into_iter().map(ElevationSampleDto::from).collect()),
            dem_source: dem_source.map(DemSourceDto::from),
        }
    }
}
