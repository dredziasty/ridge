pub mod error;
pub mod map;
pub mod routes;
pub mod routing;
pub mod tiles;

#[cfg(feature = "http-client")]
mod facade {
    use crate::{
        error::RidgeError,
        routing::{RouteOutput, RoutingError, RoutingService},
        tiles::{TileData, TileHttpClient},
    };
    use std::time::Duration;

    pub struct RidgeCore {
        pub routing: RoutingService,
        pub tiles: TileHttpClient,
        pub http: reqwest::Client,
    }

    impl RidgeCore {
        pub fn init(graph_path: &str) -> Self {
            let http = reqwest::Client::builder()
                .user_agent("RidgeMapApp/0.1 (+https://github.com/ridge-map)")
                .connect_timeout(Duration::from_secs(5))
                .pool_idle_timeout(Duration::from_secs(90))
                .pool_max_idle_per_host(12)
                .tcp_keepalive(Duration::from_secs(60))
                .build()
                .expect("Failed to build HTTP client");

            let routing = RoutingService::spawn_loader(graph_path);
            let tiles = TileHttpClient::new(http.clone());

            Self {
                routing,
                tiles,
                http,
            }
        }

        pub fn from_routing_engine(engine: crate::routing::RoutingEngine) -> Self {
            let http = reqwest::Client::builder()
                .user_agent("RidgeMapApp/0.1 (+https://github.com/ridge-map)")
                .connect_timeout(Duration::from_secs(5))
                .build()
                .expect("Failed to build HTTP client");

            let routing = RoutingService::from_engine(engine);
            let tiles = TileHttpClient::new(http.clone());

            Self {
                routing,
                tiles,
                http,
            }
        }

        pub async fn find_route(
            &self,
            lon1: f32,
            lat1: f32,
            lon2: f32,
            lat2: f32,
        ) -> Result<RouteOutput, RidgeError> {
            self.routing
                .find_route(lon1, lat1, lon2, lat2)
                .await
                .map_err(|err| match err {
                    RoutingError::StartPointOutOfRange
                    | RoutingError::EndPointOutOfRange
                    | RoutingError::NoConnection
                    | RoutingError::SearchBudgetExceeded { .. } => {
                        RidgeError::InvalidInput(err.to_string())
                    }
                    other => RidgeError::Routing(other),
                })
        }

        pub fn is_routing_ready(&self) -> bool {
            self.routing.is_ready()
        }

        pub fn is_allowed_url(&self, raw: &str) -> bool {
            self.tiles.is_allowed_url(raw)
        }

        pub fn set_allowed_hosts_from_urls(&self, provider_urls: impl IntoIterator<Item = String>) {
            self.tiles.set_allowed_hosts_from_urls(provider_urls);
        }

        pub async fn get_tile(&self, url: &str) -> Result<TileData, RidgeError> {
            self.tiles.get_tile(url).await
        }
    }
}

#[cfg(feature = "http-client")]
pub use facade::RidgeCore;
