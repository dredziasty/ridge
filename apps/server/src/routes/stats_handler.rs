use super::{
    dto::RouteSummary,
    service,
    stats_dto::{RouteStatsQuery, RouteStatsResponseDto, SetRouteStatsExclusionPayload},
};
use crate::{
    auth::AuthUser,
    error::ApiError,
    realtime::{ClientId, RealtimeHub},
};
use axum::{
    Json,
    extract::{Path, Query, State},
};
use sqlx::PgPool;
use std::sync::Arc;
use uuid::Uuid;

pub async fn get_route_stats(
    State(db): State<PgPool>,
    user: AuthUser,
    Query(query): Query<RouteStatsQuery>,
) -> Result<Json<RouteStatsResponseDto>, ApiError> {
    let stats = service::get_route_stats(&db, user.id, query).await?;
    Ok(Json(stats))
}

pub async fn set_route_stats_exclusion(
    State(db): State<PgPool>,
    State(realtime): State<Arc<RealtimeHub>>,
    user: AuthUser,
    client_id: ClientId,
    Path(id): Path<Uuid>,
    Json(payload): Json<SetRouteStatsExclusionPayload>,
) -> Result<Json<RouteSummary>, ApiError> {
    let summary = service::set_route_stats_exclusion(
        &db,
        realtime.as_ref(),
        id,
        user.id,
        payload.exclude_from_stats,
        client_id.as_deref(),
    )
    .await?;
    Ok(Json(summary))
}
