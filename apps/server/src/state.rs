use crate::{
    auth::AuthState,
    dem::DemService,
    jobs::JobQueue,
    realtime::RealtimeHub,
    storage::{PhotoStorage, ReleaseStorage},
};
use axum::extract::FromRef;
use ridge_cache::TieredTileCache;
use ridge_core::RidgeCore;
use sqlx::PgPool;
use std::sync::Arc;

#[derive(Clone, FromRef)]
pub struct AppState {
    pub core: Arc<RidgeCore>,
    pub db: PgPool,
    pub tile_cache: Arc<TieredTileCache>,
    pub dem: Arc<DemService>,
    pub auth_state: AuthState,
    pub photo_storage: Arc<dyn PhotoStorage>,
    pub release_storage: Arc<dyn ReleaseStorage>,
    pub job_queue: Arc<JobQueue>,
    pub realtime: Arc<RealtimeHub>,
}
