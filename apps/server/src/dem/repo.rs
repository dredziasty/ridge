use sqlx::{FromRow, PgPool};

#[derive(FromRow)]
pub struct WaterGeoJsonRow {
    pub geojson: Option<String>,
}

pub async fn has_water_features(db: &PgPool) -> Result<bool, sqlx::Error> {
    sqlx::query_scalar("SELECT EXISTS(SELECT 1 FROM water_features)")
        .fetch_one(db)
        .await
}

pub async fn find_water_geojson_in_bbox(
    db: &PgPool,
    min_lon: f64,
    min_lat: f64,
    max_lon: f64,
    max_lat: f64,
) -> Result<Vec<WaterGeoJsonRow>, sqlx::Error> {
    sqlx::query_as::<_, WaterGeoJsonRow>(
        "SELECT ST_AsGeoJSON(ST_Intersection(geom, ST_MakeEnvelope($1, $2, $3, $4, 4326))) AS geojson
         FROM water_features
         WHERE geom && ST_MakeEnvelope($1, $2, $3, $4, 4326)
           AND ST_Intersects(geom, ST_MakeEnvelope($1, $2, $3, $4, 4326))",
    )
    .bind(min_lon)
    .bind(min_lat)
    .bind(max_lon)
    .bind(max_lat)
    .fetch_all(db)
    .await
}
