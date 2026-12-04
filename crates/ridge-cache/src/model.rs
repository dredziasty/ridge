
use bytes::Bytes;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

#[derive(Debug, Clone)]
pub struct CachedTile {
    pub content_type: String,
    pub etag: String,
    pub data: Bytes,
    pub fetched_at: u64,
}

impl CachedTile {
    pub fn new(content_type: String, data: Bytes) -> Self {
        let etag = compute_etag(&data);
        Self {
            content_type,
            etag,
            data,
            fetched_at: unix_now_secs(),
        }
    }

    pub fn age_secs(&self) -> u64 {
        unix_now_secs().saturating_sub(self.fetched_at)
    }

    pub fn remaining_ttl_secs(&self, ttl: Duration) -> u64 {
        ttl.as_secs().saturating_sub(self.age_secs())
    }

    pub fn approx_size_bytes(&self) -> usize {
        self.data.len() + self.content_type.len() + self.etag.len() + 64
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub(crate) struct TileMeta {
    pub content_type: String,
    pub etag: String,
    pub fetched_at: u64,
    pub size_bytes: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub enum CacheStatus {
    HitRam = 0,
    HitDisk = 1,
    Stale = 2,
    Miss = 3,
}

impl CacheStatus {
    pub fn as_header_value(self) -> &'static str {
        match self {
            Self::HitRam => "HIT-RAM",
            Self::HitDisk => "HIT-DISK",
            Self::Stale => "STALE",
            Self::Miss => "MISS",
        }
    }
}

#[derive(Debug, Clone)]
pub struct CacheLookup {
    pub tile: CachedTile,
    pub status: CacheStatus,
}

#[derive(Debug, Clone, Serialize)]
pub struct CacheStats {
    pub ram_entries: u64,
    pub ram_bytes: u64,
    pub disk_entries: u64,
    pub disk_bytes: u64,
}

#[derive(Debug, Clone, Copy)]
pub struct CachePolicy {
    pub ttl: Duration,
    pub stale_grace: Duration,
}

impl CachePolicy {
    pub const fn new(ttl: Duration, stale_grace: Duration) -> Self {
        Self { ttl, stale_grace }
    }
}

#[derive(Debug, Clone)]
pub struct CacheConfig {
    pub max_ram_bytes: u64,
    pub max_disk_bytes: u64,
    pub ttl: Duration,
    pub stale_grace: Duration,
}

impl CacheConfig {
    pub fn default_policy(&self) -> CachePolicy {
        CachePolicy {
            ttl: self.ttl,
            stale_grace: self.stale_grace,
        }
    }

    /// Production defaults for ridge-server: 256 MB RAM, 2 GB disk, 7d TTL + 7d SWR grace.
    pub fn server_default() -> Self {
        Self {
            max_ram_bytes: 256 * 1024 * 1024,
            max_disk_bytes: 2 * 1024 * 1024 * 1024,
            ttl: Duration::from_secs(7 * 24 * 3600),
            stale_grace: Duration::from_secs(7 * 24 * 3600),
        }
    }

    /// Production defaults for desktop/mobile clients: 64 MB RAM, 512 MB disk, 14d TTL + 7d offline grace.
    pub fn client_default() -> Self {
        Self {
            max_ram_bytes: 64 * 1024 * 1024,
            max_disk_bytes: 512 * 1024 * 1024,
            ttl: Duration::from_secs(14 * 24 * 3600),
            stale_grace: Duration::from_secs(7 * 24 * 3600),
        }
    }
}

pub fn unix_now_secs() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Computes a strong HTTP ETag from the first 16 bytes of SHA-256.
pub fn compute_etag(data: &[u8]) -> String {
    let digest = Sha256::digest(data);
    let mut out = String::with_capacity(34);
    out.push('"');
    for byte in &digest[..16] {
        use std::fmt::Write;
        let _ = write!(&mut out, "{byte:02x}");
    }
    out.push('"');
    out
}