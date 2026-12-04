use super::{
    dto::{
        AlongRoutePayload, AlongRoutePlacesResponse, PlaceDto, PlaceSearchResponse,
        RecordRecentPlacePayload, SearchQuery,
    },
    error::PlaceError,
    service,
};
use crate::{auth::AuthUser, error::ApiError};
use axum::{
    Json,
    extract::{Path, Query, State},
    http::StatusCode,
};
use sqlx::PgPool;

impl From<PlaceError> for ApiError {
    fn from(err: PlaceError) -> Self {
        match err {
            PlaceError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            PlaceError::Storage(sql_err) => Self::from_db(sql_err, "places"),
        }
    }
}

pub async fn list_recent_places(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<Json<Vec<PlaceDto>>, ApiError> {
    Ok(Json(service::list_recent_places(&db, user.id).await?))
}

pub async fn record_recent_place(
    State(db): State<PgPool>,
    user: AuthUser,
    Json(payload): Json<RecordRecentPlacePayload>,
) -> Result<StatusCode, ApiError> {
    service::record_recent_place(&db, user.id, payload).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_recent_place(
    State(db): State<PgPool>,
    user: AuthUser,
    Path(place_id): Path<String>,
) -> Result<StatusCode, ApiError> {
    service::delete_recent_place(&db, user.id, &place_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn clear_recent_places(
    State(db): State<PgPool>,
    user: AuthUser,
) -> Result<StatusCode, ApiError> {
    service::clear_recent_places(&db, user.id).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn search_places(
    State(db): State<PgPool>,
    Query(query): Query<SearchQuery>,
) -> Result<Json<PlaceSearchResponse>, ApiError> {
    Ok(Json(service::search_places(&db, query).await?))
}

pub async fn places_along_route(
    State(db): State<PgPool>,
    Json(payload): Json<AlongRoutePayload>,
) -> Result<Json<AlongRoutePlacesResponse>, ApiError> {
    Ok(Json(service::places_along_route(&db, payload).await?))
}
