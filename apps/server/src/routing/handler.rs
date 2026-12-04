use super::{
    dto::{RouteQueryDto, RouteResponseDto},
    error::RoutingError,
    service,
};
use crate::{error::ApiError, state::AppState};
use axum::{
    Json,
    extract::{Query, State},
};

impl From<RoutingError> for ApiError {
    fn from(err: RoutingError) -> Self {
        match err {
            RoutingError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            RoutingError::NotFound(msg) => Self::not_found("route_not_found", msg),
            RoutingError::Internal(msg) => {
                tracing::error!(error = %msg, "Routing internal error");
                Self::internal()
            }
        }
    }
}

pub async fn handle_route(
    State(state): State<AppState>,
    Query(query): Query<RouteQueryDto>,
) -> Result<Json<RouteResponseDto>, ApiError> {
    let calc = service::calculate_route(
        &state.core,
        &state.dem,
        query.lon1,
        query.lat1,
        query.lon2,
        query.lat2,
    )
    .await?;

    Ok(Json(RouteResponseDto::from_parts(
        calc.route,
        calc.ascent_m,
        calc.elevation_profile,
        calc.dem_source,
    )))
}
