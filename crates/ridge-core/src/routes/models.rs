use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
pub struct ElevationSample {
    pub distance_m: f64,
    pub elevation_m: f64,
}
