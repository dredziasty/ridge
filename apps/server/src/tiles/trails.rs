use super::error::TileError;
use bytes::Bytes;
use pmtiles::{AsyncPmTilesReader, Compression, FileBackend, HashMapCache, Header, TileCoord};
use sha2::{Digest, Sha256};
use std::path::Path;
use tracing::{info, warn};

pub const DEFAULT_TRAILS_PMTILES_PATH: &str = "data/trails.pmtiles";
pub const BUNDLED_TRAILS_PMTILES_PATH: &str = "/app/assets/trails.pmtiles";
pub const TRAILS_PMTILES_ENV: &str = "RIDGE_TRAILS_PMTILES_PATH";
pub const TRAILS_TILES_URL_TEMPLATE: &str = "/tiles/trails/{z}/{x}/{y}.pbf";
pub const MAX_TRAILS_ZOOM: u8 = 14;

#[derive(Debug, Clone)]
pub struct TrailTilePayload {
    pub bytes: Bytes,
    pub gzipped: bool,
    pub etag: String,
}

struct TrailArchive {
    reader: AsyncPmTilesReader<FileBackend, HashMapCache>,
    fingerprint: String,
    tile_compression: Compression,
    min_zoom: u8,
    max_zoom: u8,
}

/// Serves vector hiking trail tiles (MVT) from a local PMTiles v3 archive.
///
/// Degrades gracefully to unavailable mode when `data/trails.pmtiles` is absent.
pub struct TrailTilesService {
    archive: Option<TrailArchive>,
}

impl TrailTilesService {
    pub fn empty() -> Self {
        Self { archive: None }
    }

    pub async fn open_from_env() -> Self {
        if let Ok(raw) = std::env::var(TRAILS_PMTILES_ENV) {
            let trimmed = raw.trim();
            if !trimmed.is_empty() {
                return Self::open_optional(trimmed).await;
            }
        }
        Self::open_first_available(&[
            Path::new(DEFAULT_TRAILS_PMTILES_PATH),
            Path::new(BUNDLED_TRAILS_PMTILES_PATH),
        ])
        .await
    }

    pub async fn open_first_available(candidates: &[&Path]) -> Self {
        let mut last_error: Option<String> = None;
        for path in candidates {
            match tokio::fs::try_exists(path).await {
                Ok(true) => match Self::open(path).await {
                    Ok(service) => {
                        if let Some(archive) = &service.archive {
                            info!(
                                path = %path.display(),
                                min_zoom = archive.min_zoom,
                                max_zoom = archive.max_zoom,
                                compression = ?archive.tile_compression,
                                fingerprint = %archive.fingerprint,
                                "Vector hiking trails PMTiles archive loaded"
                            );
                        }
                        return service;
                    }
                    Err(err) => {
                        warn!(
                            path = %path.display(),
                            error = %err,
                            "Failed to open vector hiking trails PMTiles archive; trying fallback if available"
                        );
                        last_error = Some(err.to_string());
                    }
                },
                Ok(false) => {}
                Err(err) => {
                    last_error = Some(format!("Failed to check {}: {err}", path.display()));
                }
            }
        }

        let checked = candidates
            .iter()
            .map(|p| p.display().to_string())
            .collect::<Vec<_>>()
            .join(", ");
        warn!(
            paths = %checked,
            error = last_error.as_deref().unwrap_or("archive file not found"),
            "Vector hiking trails PMTiles archive unavailable; /tiles/trails will return 404"
        );
        Self::empty()
    }

    pub async fn open_optional(path: impl AsRef<Path>) -> Self {
        let path_ref = path.as_ref();
        match Self::open(path_ref).await {
            Ok(service) => {
                if let Some(archive) = &service.archive {
                    info!(
                        path = %path_ref.display(),
                        min_zoom = archive.min_zoom,
                        max_zoom = archive.max_zoom,
                        compression = ?archive.tile_compression,
                        fingerprint = %archive.fingerprint,
                        "Vector hiking trails PMTiles archive loaded"
                    );
                }
                service
            }
            Err(err) => {
                warn!(
                    path = %path_ref.display(),
                    error = %err,
                    "Vector hiking trails PMTiles archive unavailable; /tiles/trails will return 404"
                );
                Self::empty()
            }
        }
    }

    pub async fn open(path: impl AsRef<Path>) -> Result<Self, TileError> {
        let path_ref = path.as_ref();
        let file_meta = tokio::fs::metadata(path_ref).await.map_err(|err| {
            TileError::Internal(format!("Failed to stat {}: {err}", path_ref.display()))
        })?;

        let reader = AsyncPmTilesReader::new_with_path_and_cache(path_ref, HashMapCache::default())
            .await
            .map_err(|err| {
                TileError::Internal(format!(
                    "Failed to open PMTiles {}: {err}",
                    path_ref.display()
                ))
            })?;

        let header = reader.get_header();
        let metadata_json = reader.get_metadata().await.unwrap_or_default();
        let fingerprint = compute_archive_fingerprint(header, &metadata_json, file_meta.len());
        let tile_compression = header.tile_compression;
        let min_zoom = header.min_zoom;
        let max_zoom = header.max_zoom.min(MAX_TRAILS_ZOOM);

        Ok(Self {
            archive: Some(TrailArchive {
                reader,
                fingerprint,
                tile_compression,
                min_zoom,
                max_zoom,
            }),
        })
    }

    pub fn is_available(&self) -> bool {
        self.archive.is_some()
    }

    pub fn tiles_url(&self) -> Option<String> {
        self.is_available()
            .then(|| TRAILS_TILES_URL_TEMPLATE.to_string())
    }

    pub async fn get_trail_tile(
        &self,
        z: u8,
        x: u32,
        y: u32,
    ) -> Result<Option<TrailTilePayload>, TileError> {
        if z > MAX_TRAILS_ZOOM {
            return Err(TileError::InvalidInput(format!(
                "Trail tile zoom {z} exceeds maximum supported zoom {MAX_TRAILS_ZOOM}"
            )));
        }

        let coord = TileCoord::new(z, x, y).map_err(|_| {
            TileError::InvalidInput(format!("Trail tile coordinates ({z}/{x}/{y}) out of range"))
        })?;

        let Some(archive) = &self.archive else {
            return Err(TileError::TrailsUnavailable);
        };

        if z < archive.min_zoom || z > archive.max_zoom {
            return Ok(None);
        }

        let (raw_tile, gzipped) = match archive.tile_compression {
            Compression::Gzip => (
                archive
                    .reader
                    .get_tile(coord)
                    .await
                    .map_err(|err| TileError::Internal(format!("PMTiles read error: {err}")))?,
                true,
            ),
            Compression::None => (
                archive
                    .reader
                    .get_tile(coord)
                    .await
                    .map_err(|err| TileError::Internal(format!("PMTiles read error: {err}")))?,
                false,
            ),
            _ => (
                archive
                    .reader
                    .get_tile_decompressed(coord)
                    .await
                    .map_err(|err| TileError::Internal(format!("PMTiles decode error: {err}")))?,
                false,
            ),
        };

        let Some(bytes) = raw_tile.filter(|b| !b.is_empty()) else {
            return Ok(None);
        };

        let etag = format!("\"trails-{}-{z}-{x}-{y}\"", archive.fingerprint);
        Ok(Some(TrailTilePayload {
            bytes,
            gzipped,
            etag,
        }))
    }
}

pub fn parse_pbf_y(segment: &str) -> Result<u32, TileError> {
    let raw_y = segment
        .strip_suffix(".pbf")
        .ok_or_else(|| TileError::InvalidInput("Trail tile path must end with .pbf".into()))?;
    raw_y
        .parse::<u32>()
        .map_err(|_| TileError::InvalidInput("Invalid trail tile y coordinate".into()))
}

fn compute_archive_fingerprint(header: &Header, metadata_json: &str, file_len: u64) -> String {
    let mut hasher = Sha256::new();
    hasher.update(b"ridge-trails-v1:");
    hasher.update([header.spec_version(), header.min_zoom, header.max_zoom]);
    hasher.update(file_len.to_le_bytes());
    if let Some(n) = header.n_addressed_tiles() {
        hasher.update(n.get().to_le_bytes());
    }
    if let Some(n) = header.n_tile_entries() {
        hasher.update(n.get().to_le_bytes());
    }
    hasher.update(header.min_longitude.to_bits().to_le_bytes());
    hasher.update(header.min_latitude.to_bits().to_le_bytes());
    hasher.update(header.max_longitude.to_bits().to_le_bytes());
    hasher.update(header.max_latitude.to_bits().to_le_bytes());
    hasher.update(metadata_json.as_bytes());
    let digest = hasher.finalize();
    digest[..8].iter().map(|b| format!("{b:02x}")).collect()
}

#[cfg(test)]
#[path = "trails_tests.rs"]
mod tests;
