use super::projection::{DemCropParams, build_local_projection};
use crate::{
    places::service as places_service,
    routes::{
        error::RouteError,
        export_dto::{RoutePlaceDto, RoutePlacesResponse},
    },
};
use sqlx::PgPool;

#[allow(clippy::too_many_arguments)]
pub async fn find_route_places(
    db: &PgPool,
    route_coords: &[[f32; 2]],
    margin_pct: f64,
    rotation_deg: f64,
    offset_x_pct: f64,
    offset_y_pct: f64,
    square_crop: bool,
    limit: usize,
) -> Result<RoutePlacesResponse, RouteError> {
    if !margin_pct.is_finite() || !(2.0..=100.0).contains(&margin_pct) {
        return Err(RouteError::InvalidInput(
            "margin_pct must be between 2 and 100".into(),
        ));
    }
    if !rotation_deg.is_finite() || !(-180.0..=180.0).contains(&rotation_deg) {
        return Err(RouteError::InvalidInput(
            "rotation_deg must be between -180 and 180".into(),
        ));
    }
    if !offset_x_pct.is_finite()
        || !(-40.0..=40.0).contains(&offset_x_pct)
        || !offset_y_pct.is_finite()
        || !(-40.0..=40.0).contains(&offset_y_pct)
    {
        return Err(RouteError::InvalidInput(
            "offset_x_pct/offset_y_pct must be between -40 and 40".into(),
        ));
    }

    if !places_service::has_indexed_places(db).await? {
        return Ok(RoutePlacesResponse {
            items: Vec::new(),
            indexed: false,
        });
    }

    if route_coords.len() < 2 {
        return Err(RouteError::InvalidInput(
            "Route needs at least 2 coordinates".into(),
        ));
    }

    let crop = DemCropParams {
        margin_pct,
        rotation_deg,
        offset_x_pct,
        offset_y_pct,
        square_crop,
    };
    let (proj, route_local_m) = build_local_projection(route_coords, crop)?;
    let (min_lon, min_lat, max_lon, max_lat) = proj.lon_lat_bounds();

    let rows =
        places_service::find_places_in_bbox(db, min_lon, min_lat, max_lon, max_lat).await?;

    let pad_x = proj.width_m * 0.02;
    let pad_y = proj.depth_m * 0.02;
    let mut items: Vec<RoutePlaceDto> = rows
        .into_iter()
        .filter_map(|row| {
            let [x_m, y_m] = proj.project(row.lon, row.lat);
            if x_m < pad_x
                || x_m > proj.width_m - pad_x
                || y_m < pad_y
                || y_m > proj.depth_m - pad_y
            {
                return None;
            }
            let dist_m = places_service::point_to_polyline_dist_m([x_m, y_m], &route_local_m);
            Some(RoutePlaceDto {
                id: row.id.to_string(),
                name: row.name,
                kind: row.kind,
                elevation_m: row.elevation_m,
                lon: row.lon,
                lat: row.lat,
                x_m: (x_m * 10.0).round() / 10.0,
                y_m: (y_m * 10.0).round() / 10.0,
                distance_to_route_m: dist_m.round(),
                on_route: dist_m <= 250.0,
                importance: row.importance,
            })
        })
        .collect();

    items.sort_by(|a, b| {
        let rank = |p: &RoutePlaceDto| -> u8 {
            match (p.on_route, p.kind.as_str()) {
                (true, "peak") => 0,
                (true, "hut") => 1,
                (true, _) => 2,
                (false, "peak") => 3,
                (false, "hut") => 4,
                (false, _) => 5,
            }
        };
        rank(a)
            .cmp(&rank(b))
            .then_with(|| b.elevation_m.unwrap_or(-1).cmp(&a.elevation_m.unwrap_or(-1)))
            .then_with(|| b.importance.cmp(&a.importance))
            .then_with(|| a.name.cmp(&b.name))
    });

    items.truncate(limit.clamp(1, 30));

    Ok(RoutePlacesResponse {
        items,
        indexed: true,
    })
}
