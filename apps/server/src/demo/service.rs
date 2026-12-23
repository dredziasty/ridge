use super::{
    config::{DEMO_TERRAIN_MAX_BODY_BYTES, DemoConfig},
    dto::{DemoBoundsDto, DemoConfigDto, DemoRoutingQueryDto, DemoTerrainRequestDto},
    error::DemoError,
    rate_limit::DemoRateLimiter,
    turnstile::{
        DemoSessionClaims, IssuedDemoSession, TurnstileVerifier, issue_session_token,
        verify_session_token,
    },
};
use crate::{
    dem::DemService,
    routes::{EphemeralTerrain, EphemeralTerrainParams, sample_ephemeral_terrain},
    routing::service::{CalculatedRoute, calculate_route},
};
use chrono::Utc;
use ridge_core::{RidgeCore, routing::haversine_m};
use sqlx::PgPool;
use std::{net::IpAddr, time::Instant};

const MIN_GRID_POINTS: usize = 32;
const MAX_PLACES_LIMIT: usize = 30;
const MAX_DEGREE_SPAN_PRECHECK: f64 = 10.0;

pub struct DemoService {
    config: DemoConfig,
    turnstile: TurnstileVerifier,
    rate_limiter: DemoRateLimiter,
}

impl DemoService {
    pub fn new(config: DemoConfig) -> Self {
        let turnstile = TurnstileVerifier::new(
            config.turnstile_verify_url.clone(),
            config.turnstile_secret_key.clone(),
            config.turnstile_expected_hostname.clone(),
        );
        let rate_limiter = DemoRateLimiter::from_config(&config);
        Self {
            config,
            turnstile,
            rate_limiter,
        }
    }

    pub fn config(&self) -> &DemoConfig {
        &self.config
    }

    #[cfg(test)]
    pub fn rate_limiter(&self) -> &DemoRateLimiter {
        &self.rate_limiter
    }

    pub fn public_config(&self) -> DemoConfigDto {
        DemoConfigDto {
            enabled: self.config.enabled,
            turnstile_site_key: self.config.turnstile_site_key.clone(),
            session_ttl_secs: self.config.session_ttl_secs,
            bounds: DemoBoundsDto {
                max_routing_distance_km: self.config.max_routing_distance_km,
                max_terrain_span_km: self.config.max_terrain_span_km,
                max_terrain_points: self.config.max_terrain_points,
                max_terrain_grid: self.config.max_terrain_grid,
                max_terrain_body_bytes: DEMO_TERRAIN_MAX_BODY_BYTES,
            },
        }
    }

    pub async fn create_session(
        &self,
        client_ip: IpAddr,
        turnstile_token: &str,
    ) -> Result<IssuedDemoSession, DemoError> {
        self.ensure_enabled()?;
        self.rate_limiter.check_session_ip(client_ip, Instant::now())?;
        self.turnstile.verify(turnstile_token, Some(client_ip)).await?;
        issue_session_token(
            &self.config.session_secret,
            Utc::now().timestamp(),
            self.config.session_ttl_secs,
        )
    }

    pub fn verify_session(&self, raw_cookie: Option<&str>) -> Result<DemoSessionClaims, DemoError> {
        self.ensure_enabled()?;
        let token = raw_cookie
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .ok_or(DemoError::SessionRequired)?;
        verify_session_token(token, &self.config.session_secret, Utc::now().timestamp())
    }

    pub async fn calculate_demo_route(
        &self,
        core: &RidgeCore,
        dem: &DemService,
        client_ip: IpAddr,
        session: &DemoSessionClaims,
        query: DemoRoutingQueryDto,
    ) -> Result<CalculatedRoute, DemoError> {
        self.ensure_enabled()?;
        self.rate_limiter
            .check_routing(client_ip, &session.session_id, Instant::now())?;
        validate_lon_lat(query.lon1, query.lat1)?;
        validate_lon_lat(query.lon2, query.lat2)?;

        let straight_line_m = f64::from(haversine_m(
            [query.lon1, query.lat1],
            [query.lon2, query.lat2],
        ));
        let max_distance_m = self.config.max_routing_distance_km * 1000.0;
        if straight_line_m > max_distance_m {
            return Err(DemoError::InvalidInput(format!(
                "Demo routing distance ({:.1} km) exceeds maximum allowed {:.0} km",
                straight_line_m / 1000.0,
                self.config.max_routing_distance_km
            )));
        }

        let _permit = self.rate_limiter.try_acquire_concurrency()?;

        let calculated =
            calculate_route(core, dem, query.lon1, query.lat1, query.lon2, query.lat2).await?;
        Ok(calculated)
    }

    pub async fn sample_demo_terrain(
        &self,
        db: &PgPool,
        dem: &DemService,
        client_ip: IpAddr,
        session: &DemoSessionClaims,
        req: DemoTerrainRequestDto,
    ) -> Result<EphemeralTerrain, DemoError> {
        self.ensure_enabled()?;
        self.rate_limiter
            .check_terrain(client_ip, &session.session_id, Instant::now())?;
        self.validate_terrain_polyline(&req.coordinates)?;

        let _permit = self.rate_limiter.try_acquire_concurrency()?;

        let params = EphemeralTerrainParams {
            margin_pct: req.margin_pct,
            rotation_deg: req.rotation_deg,
            offset_x_pct: req.offset_x_pct,
            offset_y_pct: req.offset_y_pct,
            square_crop: req.square_crop,
            max_grid: req
                .max_grid
                .clamp(MIN_GRID_POINTS, self.config.max_terrain_grid),
            max_span_m: self.config.max_terrain_span_km * 1000.0,
            places_limit: req.places_limit.clamp(1, MAX_PLACES_LIMIT),
        };

        let terrain = sample_ephemeral_terrain(db, dem, &req.coordinates, params).await?;
        Ok(terrain)
    }

    fn ensure_enabled(&self) -> Result<(), DemoError> {
        if self.config.enabled {
            Ok(())
        } else {
            Err(DemoError::Disabled)
        }
    }

    fn validate_terrain_polyline(&self, coordinates: &[[f32; 2]]) -> Result<(), DemoError> {
        if coordinates.len() < 2 {
            return Err(DemoError::InvalidInput(
                "Terrain request requires at least 2 coordinates".into(),
            ));
        }
        if coordinates.len() > self.config.max_terrain_points {
            return Err(DemoError::InvalidInput(format!(
                "Terrain polyline exceeds maximum of {} points",
                self.config.max_terrain_points
            )));
        }

        let mut min_lon = f64::INFINITY;
        let mut max_lon = f64::NEG_INFINITY;
        let mut min_lat = f64::INFINITY;
        let mut max_lat = f64::NEG_INFINITY;

        for &[lon, lat] in coordinates {
            validate_lon_lat(lon, lat)?;
            min_lon = min_lon.min(f64::from(lon));
            max_lon = max_lon.max(f64::from(lon));
            min_lat = min_lat.min(f64::from(lat));
            max_lat = max_lat.max(f64::from(lat));
        }

        if (max_lon - min_lon) > MAX_DEGREE_SPAN_PRECHECK
            || (max_lat - min_lat) > MAX_DEGREE_SPAN_PRECHECK
        {
            return Err(DemoError::InvalidInput(format!(
                "Terrain spatial span exceeds maximum allowed {:.0} km",
                self.config.max_terrain_span_km
            )));
        }

        let mid_lat = (0.5 * (min_lat + max_lat)) as f32;
        let mid_lon = (0.5 * (min_lon + max_lon)) as f32;
        let width_m = f64::from(haversine_m(
            [min_lon as f32, mid_lat],
            [max_lon as f32, mid_lat],
        ));
        let height_m = f64::from(haversine_m(
            [mid_lon, min_lat as f32],
            [mid_lon, max_lat as f32],
        ));
        let max_span_m = self.config.max_terrain_span_km * 1000.0;
        let span_m = width_m.max(height_m);

        if span_m > max_span_m {
            return Err(DemoError::InvalidInput(format!(
                "Terrain spatial span ({:.1} km) exceeds maximum allowed {:.0} km",
                span_m / 1000.0,
                self.config.max_terrain_span_km
            )));
        }

        Ok(())
    }
}

fn validate_lon_lat(lon: f32, lat: f32) -> Result<(), DemoError> {
    if !lon.is_finite()
        || !lat.is_finite()
        || !(-180.0..=180.0).contains(&lon)
        || !(-85.0..=85.0).contains(&lat)
    {
        return Err(DemoError::InvalidInput(
            "Coordinates must be finite and within [-180, 180] x [-85, 85]".into(),
        ));
    }
    Ok(())
}
