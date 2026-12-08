use super::super::error::TileError;
use crate::{
    dem::{DEM_CACHE_POLICY, MAX_DEM_ZOOM, is_dem_url},
    telemetry::metrics::record_tile_cache_lookup,
};
use ridge_cache::{CacheLookup, CachePolicy, CacheStats, TieredTileCache};
use ridge_core::{RidgeCore, tiles::MAX_ZOOM_LIMIT};
use std::sync::Arc;

pub fn policy_for_url(cache: &TieredTileCache, url: &str) -> CachePolicy {
    if is_dem_url(url) {
        DEM_CACHE_POLICY
    } else {
        cache.config().default_policy()
    }
}

pub async fn fetch_tile(
    core: &Arc<RidgeCore>,
    cache: &TieredTileCache,
    url: &str,
    foreground: bool,
) -> Result<CacheLookup, TileError> {
    if !core.is_allowed_url(url) {
        return Err(TileError::Forbidden("Domain not allowed"));
    }
    validate_proxy_tile_zoom(url)?;

    let started = std::time::Instant::now();
    let core = Arc::clone(core);
    let target_url = url.to_owned();
    let fetch = move || async move {
        let tile = core.get_tile(&target_url).await?;
        Ok::<_, TileError>((tile.content_type, tile.data))
    };

    let policy = policy_for_url(cache, url);
    let result = if foreground {
        cache
            .get_or_fetch_foreground_with_policy(url, policy, fetch)
            .await
    } else {
        cache.get_or_fetch_with_policy(url, policy, fetch).await
    };

    let lookup = result.map_err(|err| match Arc::try_unwrap(err) {
        Ok(error) => error,
        Err(shared) => TileError::Internal(shared.to_string()),
    })?;

    record_tile_cache_lookup(lookup.status.as_header_value());

    let elapsed_ms = started.elapsed().as_millis() as u64;
    if elapsed_ms >= 200 {
        tracing::debug!(
            cache = lookup.status.as_header_value(),
            elapsed_ms,
            "Slow tile"
        );
    }

    Ok(lookup)
}

pub async fn get_cache_stats(cache: &TieredTileCache) -> Result<CacheStats, TileError> {
    cache.stats().await.map_err(TileError::Cache)
}

pub async fn clear_cache(cache: &TieredTileCache) -> Result<(), TileError> {
    cache.clear().await.map_err(TileError::Cache)
}

fn is_ascii_digits(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
}

pub(super) fn extract_tile_zoom(url: &str) -> Option<u32> {
    let parsed = reqwest::Url::parse(url).ok()?;
    if let Some(segments) = parsed.path_segments() {
        let segs: Vec<&str> = segments.filter(|s| !s.is_empty()).collect();
        if segs.len() >= 3 {
            let z_seg = segs[segs.len() - 3];
            let a_seg = segs[segs.len() - 2];
            let b_raw = segs[segs.len() - 1];
            let b_clean = b_raw
                .split('.')
                .next()
                .unwrap_or("")
                .split('@')
                .next()
                .unwrap_or("");
            if is_ascii_digits(z_seg) && is_ascii_digits(a_seg) && is_ascii_digits(b_clean) {
                if let Ok(z) = z_seg.parse::<u32>() {
                    return Some(z);
                }
            }
        }
    }

    for (key, value) in parsed.query_pairs() {
        if key.eq_ignore_ascii_case("z") && is_ascii_digits(&value) {
            if let Ok(z) = value.parse::<u32>() {
                return Some(z);
            }
        }
    }

    None
}

pub(super) fn validate_proxy_tile_zoom(url: &str) -> Result<(), TileError> {
    let Some(zoom) = extract_tile_zoom(url) else {
        return Ok(());
    };
    if is_dem_url(url) && zoom > u32::from(MAX_DEM_ZOOM) {
        return Err(TileError::InvalidInput(format!(
            "DEM tile zoom {zoom} exceeds maximum supported zoom {MAX_DEM_ZOOM}"
        )));
    }
    if zoom > u32::from(MAX_ZOOM_LIMIT) {
        return Err(TileError::InvalidInput(format!(
            "Tile zoom {zoom} exceeds maximum supported zoom {MAX_ZOOM_LIMIT}"
        )));
    }
    Ok(())
}
