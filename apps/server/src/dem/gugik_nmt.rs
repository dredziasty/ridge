//! Client for the Polish GUGiK NMT 1 m point elevation service (`services.gugik.gov.pl/nmt/`).

use super::{
    DEM_CACHE_POLICY, DemService,
    crs2180::{Puwg92, is_point_in_poland, wgs84_to_puwg92},
    error::DemError,
    is_valid_gugik_elevation,
};
use bytes::Bytes;
use sha2::{Digest, Sha256};
use std::fmt::Write as _;
use std::sync::Arc;

/// Max number of points per `GetHByPointList` GET request (keeps URL comfortably < 2 KB).
const MAX_BATCH_POINTS: usize = 80;

/// Queries GUGiK NMT 1 m for all points inside Poland's bounding box.
///
/// Returns a vector of the exact same length as `points`, where `Some(h)` is a valid
/// GUGiK elevation in meters and `None` indicates either out-of-Poland, GUGiK nodata (`0.0`),
/// or a transient GUGiK timeout/error (caller should fill `None` entries from AWS Terrarium).
#[tracing::instrument(name = "dem.gugik_nmt", skip_all, fields(points = points.len()))]
pub async fn sample_points_gugik(dem: &DemService, points: &[(f64, f64)]) -> Vec<Option<f64>> {
    let mut results = vec![None; points.len()];

    let polish_points: Vec<(usize, Puwg92)> = points
        .iter()
        .enumerate()
        .filter_map(|(idx, &(lon, lat))| {
            is_point_in_poland(lon, lat).then(|| (idx, wgs84_to_puwg92(lon, lat)))
        })
        .collect();

    if polish_points.is_empty() {
        return results;
    }

    let mut handles = Vec::with_capacity(polish_points.len().div_ceil(MAX_BATCH_POINTS));

    for chunk in polish_points.chunks(MAX_BATCH_POINTS) {
        let batch: Vec<(usize, Puwg92)> = chunk.to_vec();
        let dem_ref = dem.clone();
        handles.push(tokio::spawn(async move {
            let coords: Vec<Puwg92> = batch.iter().map(|&(_, pt)| pt).collect();
            let heights = fetch_batch(&dem_ref, &coords).await;
            (batch, heights)
        }));
    }

    for handle in handles {
        match handle.await {
            Ok((batch, Some(heights))) if heights.len() == batch.len() => {
                for ((idx, _), h) in batch.into_iter().zip(heights) {
                    results[idx] = h;
                }
            }
            Ok((_, _)) => {
                // Batch failed or returned unexpected count; already logged in `fetch_batch`.
            }
            Err(err) => {
                tracing::warn!(error = %err, "GUGiK NMT batch task panicked");
            }
        }
    }

    results
}

async fn fetch_batch(dem: &DemService, coords: &[Puwg92]) -> Option<Vec<Option<f64>>> {
    if coords.is_empty() {
        return Some(Vec::new());
    }

    let list_param = format_point_list(coords);
    let cache_key = batch_cache_key(&dem.config.gugik_nmt_url, &list_param);
    let expected_len = coords.len();

    let http = dem.core.http.clone();
    let sem = Arc::clone(&dem.gugik_semaphore);
    let timeout = dem.config.gugik_timeout;
    let url = build_request_url(&dem.config.gugik_nmt_url, &list_param);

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
                .map_err(|e| DemError::Http(format!("GUGiK NMT request failed: {e}")))?;

            let status = resp.status();
            if !status.is_success() {
                return Err(DemError::Upstream {
                    status: status.as_u16(),
                    message: "GUGiK NMT upstream error".into(),
                });
            }

            let text = resp
                .text()
                .await
                .map_err(|e| DemError::Http(format!("GUGiK NMT body read error: {e}")))?;

            // Validate before caching so error pages or truncated bodies never pollute redb.
            let parsed = parse_point_list_response(&text, expected_len)
                .ok_or_else(|| DemError::Decode("GUGiK NMT response format mismatch".into()))?;
            if parsed.len() != expected_len {
                return Err(DemError::Decode("GUGiK NMT response count mismatch".into()));
            }

            Ok::<_, DemError>(("text/plain".to_string(), Bytes::from(text)))
        })
        .await;

    match lookup {
        Ok(hit) => {
            let text = std::str::from_utf8(&hit.tile.data).ok()?;
            parse_point_list_response(text, expected_len)
        }
        Err(err) => {
            tracing::warn!(
                error = %err,
                points = expected_len,
                "GUGiK NMT batch unavailable; falling back to Terrarium"
            );
            None
        }
    }
}

fn format_point_list(coords: &[Puwg92]) -> String {
    let mut out = String::with_capacity(coords.len() * 19);
    for (i, pt) in coords.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        // GUGiK NMT expects Polish geodetic order: Northing (X) then Easting (Y).
        let _ = write!(out, "{:.1}+{:.1}", pt.northing, pt.easting);
    }
    out
}

fn build_request_url(base_url: &str, list_param: &str) -> String {
    let sep = if base_url.contains('?') { '&' } else { '?' };
    format!("{base_url}{sep}request=GetHByPointList&list={list_param}")
}

fn batch_cache_key(base_url: &str, list_param: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(base_url.as_bytes());
    hasher.update(b"|");
    hasher.update(list_param.as_bytes());
    let digest = hasher.finalize();
    let mut hex = String::with_capacity(32);
    for byte in &digest[..16] {
        let _ = write!(hex, "{byte:02x}");
    }
    format!("gugik:nmt:v1:{hex}")
}

/// Parses GUGiK `GetHByPointList` response (`"N1 E1 H1,N2 E2 H2,..."`).
///
/// Treats `0.0`, non-numeric values, or heights outside `[-500, 9000]` as `None` (nodata).
pub fn parse_point_list_response(body: &str, expected_len: usize) -> Option<Vec<Option<f64>>> {
    let trimmed = body.trim().trim_end_matches(',');
    if trimmed.is_empty() {
        return None;
    }

    let mut out = Vec::with_capacity(expected_len);
    for item in trimmed.split(',') {
        let entry = item.trim();
        if entry.is_empty() {
            return None;
        }
        let mut parts = entry.split_whitespace();
        let _x = parts.next()?;
        let _y = parts.next()?;
        let h_str = parts.next()?;
        let parsed = h_str
            .replace(',', ".")
            .parse::<f64>()
            .ok()
            .filter(|&h| is_valid_gugik_elevation(h));
        out.push(parsed);
    }

    if out.len() == expected_len {
        Some(out)
    } else {
        None
    }
}

#[cfg(test)]
#[path = "gugik_nmt_tests.rs"]
mod tests;
