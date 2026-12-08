//! Client for the Polish GUGiK NMT 1 m WCS service (GeoTIFF float32 in EPSG:2180).

use super::{
    DEM_CACHE_POLICY, DemService,
    crs2180::{Puwg92, wgs84_to_puwg92},
    error::DemError,
    geotiff::decode_geotiff_f32,
    is_valid_gugik_elevation,
};
use sha2::{Digest, Sha256};
use std::fmt::Write as _;
use std::sync::Arc;

const MIN_WCS_PIXELS: usize = 16;
const MAX_WCS_PIXELS: usize = 1024;
/// Skip WCS for enormous (> 120 km) crops so we don't overload Geoportal; Terrarium handles them fine.
const MAX_WCS_SPAN_M: f64 = 120_000.0;
const RES_TIERS_M: &[f64] = &[2.0, 4.0, 8.0, 16.0, 32.0, 64.0];

/// Decoded single-band north-up GeoTIFF elevation raster in PUWG 1992 (EPSG:2180).
pub struct WcsRaster {
    pub min_e: f64,
    pub min_n: f64,
    pub max_e: f64,
    pub max_n: f64,
    pub width: usize,
    pub height: usize,
    /// Row-major elevations in meters (`row 0 = max_n`, `row height-1 = min_n`).
    /// Out-of-coverage / nodata pixels are stored as `f32::NAN`.
    pub data: Vec<f32>,
}

impl WcsRaster {
    /// Bilinearly samples elevation at `pt` (PUWG 1992).
    ///
    /// Returns `None` if `pt` lies outside the raster or any contributing neighbor is nodata.
    pub fn sample_bilinear(&self, pt: Puwg92) -> Option<f64> {
        let span_e = self.max_e - self.min_e;
        let span_n = self.max_n - self.min_n;
        if span_e <= 0.0 || span_n <= 0.0 || self.width < 2 || self.height < 2 {
            return None;
        }
        if pt.easting < self.min_e
            || pt.easting > self.max_e
            || pt.northing < self.min_n
            || pt.northing > self.max_n
        {
            return None;
        }

        // Pixel centers sit at (c + 0.5) / width across [min_e, max_e], and row 0 is max_n.
        let fx = (((pt.easting - self.min_e) / span_e) * self.width as f64 - 0.5)
            .clamp(0.0, (self.width - 1) as f64);
        let fy = (((self.max_n - pt.northing) / span_n) * self.height as f64 - 0.5)
            .clamp(0.0, (self.height - 1) as f64);

        let x0 = fx.floor() as usize;
        let y0 = fy.floor() as usize;
        let x1 = (x0 + 1).min(self.width - 1);
        let y1 = (y0 + 1).min(self.height - 1);
        let tx = fx - x0 as f64;
        let ty = fy - y0 as f64;

        let mut sum = 0.0;
        for (y, wy) in [(y0, 1.0 - ty), (y1, ty)] {
            let row_off = y * self.width;
            for (x, wx) in [(x0, 1.0 - tx), (x1, tx)] {
                let w = wx * wy;
                if w == 0.0 {
                    continue;
                }
                let v = f64::from(self.data[row_off + x]);
                if !is_valid_gugik_elevation(v) {
                    return None;
                }
                sum += w * v;
            }
        }

        Some(sum)
    }
}

#[derive(Debug, Clone, Copy)]
struct WcsRequestSpec {
    min_e: f64,
    min_n: f64,
    max_e: f64,
    max_n: f64,
    width: usize,
    height: usize,
}

fn plan_wcs_request(corners_lon_lat: &[(f64, f64); 4], target_pixel_m: f64) -> Option<WcsRequestSpec> {
    let mut raw_min_e = f64::INFINITY;
    let mut raw_max_e = f64::NEG_INFINITY;
    let mut raw_min_n = f64::INFINITY;
    let mut raw_max_n = f64::NEG_INFINITY;

    for &(lon, lat) in corners_lon_lat {
        let p = wgs84_to_puwg92(lon, lat);
        raw_min_e = raw_min_e.min(p.easting);
        raw_max_e = raw_max_e.max(p.easting);
        raw_min_n = raw_min_n.min(p.northing);
        raw_max_n = raw_max_n.max(p.northing);
    }

    let raw_span = (raw_max_e - raw_min_e).max(raw_max_n - raw_min_n);
    if !raw_span.is_finite() || raw_span <= 0.0 || raw_span > MAX_WCS_SPAN_M {
        return None;
    }

    // Choose a clean quantized resolution tier slightly finer than or matching target_pixel_m.
    let mut res_m = RES_TIERS_M[0];
    for &tier in RES_TIERS_M {
        if tier <= target_pixel_m * 1.15 {
            res_m = tier;
        }
    }

    // Ensure the requested raster fits within MAX_WCS_PIXELS on both axes.
    loop {
        let pad = 2.0 * res_m;
        let snap = (res_m * 10.0).max(50.0);
        let min_e = ((raw_min_e - pad) / snap).floor() * snap;
        let min_n = ((raw_min_n - pad) / snap).floor() * snap;
        let max_e = ((raw_max_e + pad) / snap).ceil() * snap;
        let max_n = ((raw_max_n + pad) / snap).ceil() * snap;

        let width = ((max_e - min_e) / res_m).round() as usize;
        let height = ((max_n - min_n) / res_m).round() as usize;

        if width <= MAX_WCS_PIXELS && height <= MAX_WCS_PIXELS {
            return Some(WcsRequestSpec {
                min_e,
                min_n,
                max_e,
                max_n,
                width: width.clamp(MIN_WCS_PIXELS, MAX_WCS_PIXELS),
                height: height.clamp(MIN_WCS_PIXELS, MAX_WCS_PIXELS),
            });
        }

        // Bump resolution up to keep pixel count within bounds.
        if let Some(&next) = RES_TIERS_M.iter().find(|&&t| t > res_m) {
            res_m = next;
        } else {
            let max_dim = width.max(height) as f64;
            let scale = max_dim / MAX_WCS_PIXELS as f64;
            return Some(WcsRequestSpec {
                min_e,
                min_n,
                max_e,
                max_n,
                width: ((width as f64 / scale).round() as usize)
                    .clamp(MIN_WCS_PIXELS, MAX_WCS_PIXELS),
                height: ((height as f64 / scale).round() as usize)
                    .clamp(MIN_WCS_PIXELS, MAX_WCS_PIXELS),
            });
        }
    }
}

/// Fetches and decodes a GUGiK NMT 1 m WCS GeoTIFF covering the given 4 WGS84 crop corners.
///
/// Returns `None` on timeout, HTTP error, non-TIFF response, or oversized extent so the
/// caller can seamlessly fall back to AWS Terrarium.
#[tracing::instrument(name = "dem.gugik_wcs", skip_all)]
pub async fn fetch_wcs_raster(
    dem: &DemService,
    corners_lon_lat: &[(f64, f64); 4],
    target_pixel_m: f64,
) -> Option<WcsRaster> {
    let spec = plan_wcs_request(corners_lon_lat, target_pixel_m)?;

    let cache_key = wcs_cache_key(&dem.config.gugik_wcs_url, &dem.config.gugik_wcs_coverage, spec);
    let url = build_wcs_url(&dem.config.gugik_wcs_url, &dem.config.gugik_wcs_coverage, spec);

    let http = dem.core.http.clone();
    let sem = Arc::clone(&dem.gugik_semaphore);
    let timeout = dem.config.gugik_wcs_timeout;

    let lookup = dem
        .tile_cache
        .get_or_fetch_with_policy(&cache_key, DEM_CACHE_POLICY, move || async move {
            let _permit = sem
                .acquire_owned()
                .await
                .map_err(|_| DemError::Internal("GUGiK semaphore closed".into()))?;

            let resp = http
                .get(&url)
                .timeout(timeout)
                .send()
                .await
                .map_err(|e| DemError::Http(format!("GUGiK WCS request failed: {e}")))?;

            let status = resp.status();
            if !status.is_success() {
                return Err(DemError::Upstream {
                    status: status.as_u16(),
                    message: "GUGiK WCS upstream error".into(),
                });
            }

            let content_type = resp
                .headers()
                .get(reqwest::header::CONTENT_TYPE)
                .and_then(|v| v.to_str().ok())
                .unwrap_or("")
                .to_ascii_lowercase();
            if !content_type.contains("tiff") && !content_type.contains("octet-stream") {
                return Err(DemError::Decode(format!(
                    "GUGiK WCS unexpected content-type: {content_type}"
                )));
            }

            let bytes = resp
                .bytes()
                .await
                .map_err(|e| DemError::Http(format!("GUGiK WCS body read error: {e}")))?;

            if bytes.len() < 8 || !(&bytes[0..2] == b"II" || &bytes[0..2] == b"MM") {
                return Err(DemError::Decode(
                    "GUGiK WCS returned invalid TIFF header".into(),
                ));
            }

            Ok::<_, DemError>(("image/tiff".to_string(), bytes))
        })
        .await;

    let tile_bytes = match lookup {
        Ok(hit) => hit.tile.data,
        Err(err) => {
            tracing::warn!(
                error = %err,
                width = spec.width,
                height = spec.height,
                "GUGiK WCS raster unavailable; falling back to Terrarium"
            );
            return None;
        }
    };

    let decoded = tokio::task::spawn_blocking(move || decode_geotiff_f32(&tile_bytes))
        .await
        .ok()?;

    match decoded {
        Ok((width, height, data)) => Some(WcsRaster {
            min_e: spec.min_e,
            min_n: spec.min_n,
            max_e: spec.max_e,
            max_n: spec.max_n,
            width,
            height,
            data,
        }),
        Err(err) => {
            tracing::warn!(error = %err, "Failed to decode GUGiK WCS GeoTIFF; falling back to Terrarium");
            None
        }
    }
}

fn build_wcs_url(base_url: &str, coverage: &str, spec: WcsRequestSpec) -> String {
    let sep = if base_url.contains('?') { '&' } else { '?' };
    // Verified live against GUGiK WCS 1.0.0: BBOX order is min_easting,min_northing,max_easting,max_northing.
    format!(
        "{base_url}{sep}SERVICE=WCS&VERSION=1.0.0&REQUEST=GetCoverage&COVERAGE={coverage}&CRS=EPSG:2180&BBOX={:.0},{:.0},{:.0},{:.0}&WIDTH={}&HEIGHT={}&FORMAT=image/tiff",
        spec.min_e, spec.min_n, spec.max_e, spec.max_n, spec.width, spec.height
    )
}

fn wcs_cache_key(base_url: &str, coverage: &str, spec: WcsRequestSpec) -> String {
    let mut hasher = Sha256::new();
    hasher.update(base_url.as_bytes());
    let digest = hasher.finalize();
    let mut url_hash = String::with_capacity(12);
    for byte in &digest[..6] {
        let _ = write!(url_hash, "{byte:02x}");
    }
    format!(
        "gugik:wcs:v1:{url_hash}:{coverage}:{}:{}:{}:{}:{}x{}",
        spec.min_e as i64,
        spec.min_n as i64,
        spec.max_e as i64,
        spec.max_n as i64,
        spec.width,
        spec.height
    )
}

#[cfg(test)]
#[path = "gugik_wcs_tests.rs"]
mod tests;
