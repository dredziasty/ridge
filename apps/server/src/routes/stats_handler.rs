use super::{
    service,
    stats_dto::{RouteStatsQuery, RouteStatsResponseDto},
};
use crate::{auth::AuthUser, error::ApiError};
use axum::{
    Json,
    extract::{Query, State},
};
use sqlx::PgPool;

pub async fn get_route_stats(
    State(db): State<PgPool>,
    user: AuthUser,
    Query(query): Query<RouteStatsQuery>,
) -> Result<Json<RouteStatsResponseDto>, ApiError> {
    let stats = service::get_route_stats(&db, user.id, query).await?;
    Ok(Json(stats))
}
