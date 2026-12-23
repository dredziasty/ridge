pub mod engine;
mod graph_index;
mod search;
mod types;

pub use engine::RoutingEngine;
pub use search::DEFAULT_MAX_EXPANDED_NODES;
pub use types::{RouteOutput, RoutingError, TrailGraph, haversine_m};

use std::sync::{Arc, OnceLock};
use tracing::{error, info};

pub struct RoutingService {
    engine: Arc<OnceLock<Arc<RoutingEngine>>>,
}

impl RoutingService {
    pub fn spawn_loader(graph_path: &str) -> Self {
        let engine = Arc::new(OnceLock::new());
        let engine_bg = Arc::clone(&engine);
        let graph_path = graph_path.to_string();

        if let Err(err) = std::thread::Builder::new()
            .name("routing-loader".into())
            .spawn(move || match RoutingEngine::load(&graph_path) {
                Ok(loaded) => {
                    let _ = engine_bg.set(Arc::new(loaded));
                    info!("Background routing engine ready");
                }
                Err(err) => {
                    error!(path = %graph_path, error = %err, "Failed to load routing graph");
                }
            })
        {
            error!(error = %err, "Failed to spawn routing loader thread");
        }

        Self { engine }
    }

    pub fn from_engine(engine: RoutingEngine) -> Self {
        let cell = OnceLock::new();
        let _ = cell.set(Arc::new(engine));
        Self {
            engine: Arc::new(cell),
        }
    }

    pub fn is_ready(&self) -> bool {
        self.engine.get().is_some()
    }

    #[cfg(feature = "http-client")]
    pub async fn find_route(
        &self,
        lon1: f32,
        lat1: f32,
        lon2: f32,
        lat2: f32,
    ) -> Result<RouteOutput, RoutingError> {
        let Some(engine) = self.engine.get().map(Arc::clone) else {
            return Err(RoutingError::NotReady);
        };

        tokio::task::spawn_blocking(move || engine.find_route(lon1, lat1, lon2, lat2))
            .await
            .map_err(|e| RoutingError::TaskJoin(e.to_string()))?
    }
}
