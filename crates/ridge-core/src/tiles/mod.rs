pub mod models;

pub use models::{
    DEFAULT_PROVIDER_MAX_ZOOM, DEM_URL, HIKING_OVERLAY_URL, MAX_ZOOM_LIMIT, MTB_OVERLAY_URL,
};

#[cfg(feature = "http-client")]
mod client;

#[cfg(feature = "http-client")]
pub use client::{TileData, TileHttpClient};
