use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::hash::{BuildHasher, Hasher};

#[derive(Debug, thiserror::Error)]
pub enum RoutingError {
    #[error("Failed to read graph file '{path}': {source}")]
    Io {
        path: String,
        #[source]
        source: std::io::Error,
    },
    #[error("Failed to decode graph file '{path}': {source}")]
    Decode {
        path: String,
        #[source]
        source: postcard::Error,
    },
    #[error("Routing engine is still loading, please try again in a moment")]
    NotReady,
    #[error("Start point is too far from trails and roads")]
    StartPointOutOfRange,
    #[error("End point is too far from trails and roads")]
    EndPointOutOfRange,
    #[error("No connection between the selected points")]
    NoConnection,
    #[error("Route search exceeded maximum work budget ({max_expanded_nodes} nodes)")]
    SearchBudgetExceeded { max_expanded_nodes: usize },
    #[error("Routing task failed: {0}")]
    TaskJoin(String),
}

#[derive(Serialize, Deserialize)]
pub struct TrailGraph {
    pub coords: Vec<[f32; 2]>, // [lon, lat]
    pub offsets: Vec<u32>,
    pub targets: Vec<u32>,
    pub weights: Vec<f32>,
}

#[derive(Serialize)]
pub struct RouteOutput {
    pub coordinates: Vec<[f32; 2]>,
    pub distance_km: f32,
}

pub fn haversine_m(a: [f32; 2], b: [f32; 2]) -> f32 {
    let r = 6_371_000.0_f64;
    let dlat = ((b[1] - a[1]) as f64).to_radians();
    let dlon = ((b[0] - a[0]) as f64).to_radians();
    let lat1 = (a[1] as f64).to_radians();
    let lat2 = (b[1] as f64).to_radians();
    let h = (dlat / 2.0).sin().powi(2) + lat1.cos() * lat2.cos() * (dlon / 2.0).sin().powi(2);
    (2.0 * r * h.sqrt().asin()) as f32
}

#[derive(Default, Clone, Copy)]
pub(crate) struct FastU32BuildHasher;

pub(crate) struct FastU32Hasher(u64);

impl BuildHasher for FastU32BuildHasher {
    type Hasher = FastU32Hasher;

    #[inline]
    fn build_hasher(&self) -> Self::Hasher {
        FastU32Hasher(0)
    }
}

impl Hasher for FastU32Hasher {
    #[inline]
    fn finish(&self) -> u64 {
        self.0
    }

    #[inline]
    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.0 = (self.0.rotate_left(5) ^ u64::from(b)).wrapping_mul(0x517cc1b727220a95);
        }
    }

    #[inline]
    fn write_u32(&mut self, i: u32) {
        self.0 = u64::from(i).wrapping_mul(0x517cc1b727220a95);
    }
}

pub(crate) type FastU32Map<V> = HashMap<u32, V, FastU32BuildHasher>;
pub(crate) type FastU32Set = HashSet<u32, FastU32BuildHasher>;
