use super::model::PlaceRecord;
use sqlx::postgres::PgPoolOptions;
use std::collections::HashMap;
use uuid::Uuid;

#[derive(sqlx::FromRow)]
struct InsertedPlaceRow {
    id: Uuid,
    osm_type: String,
    osm_id: i64,
}

pub async fn import_records_to_db(
    database_url: &str,
    records: &[PlaceRecord],
) -> Result<(usize, usize), sqlx::Error> {
    let db = PgPoolOptions::new()
        .max_connections(4)
        .connect(database_url)
        .await?;

    let mut tx = db.begin().await?;
    sqlx::query("TRUNCATE TABLE place_aliases, places")
        .execute(&mut *tx)
        .await?;

    let mut inserted_places = 0usize;
    let mut inserted_aliases = 0usize;

    for chunk in records.chunks(1000) {
        let osm_types: Vec<&str> = chunk.iter().map(|r| r.base.osm_type).collect();
        let osm_ids: Vec<i64> = chunk.iter().map(|r| r.base.osm_id).collect();
        let names: Vec<&str> = chunk.iter().map(|r| r.base.name.as_str()).collect();
        let norms: Vec<&str> = chunk.iter().map(|r| r.base.name_norm.as_str()).collect();
        let alt_names: Vec<Option<&str>> = chunk
            .iter()
            .map(|r| r.base.alt_name.as_deref())
            .collect();
        let kinds: Vec<&str> = chunk.iter().map(|r| r.base.kind).collect();
        let eles: Vec<Option<i32>> = chunk.iter().map(|r| r.base.elevation_m).collect();
        let proms: Vec<Option<i32>> = chunk.iter().map(|r| r.base.prominence_m).collect();
        let wikis: Vec<bool> = chunk.iter().map(|r| r.base.has_wiki).collect();
        let polishes: Vec<bool> = chunk.iter().map(|r| r.base.is_polish).collect();
        let lons: Vec<f64> = chunk.iter().map(|r| r.lon).collect();
        let lats: Vec<f64> = chunk.iter().map(|r| r.lat).collect();
        let imps: Vec<i16> = chunk.iter().map(|r| r.base.importance).collect();

        let rows: Vec<InsertedPlaceRow> = sqlx::query_as(
            "INSERT INTO places (
                 osm_type, osm_id, name, name_norm, alt_name, kind,
                 elevation_m, prominence_m, has_wiki, is_polish, lon, lat, importance
             )
             SELECT * FROM UNNEST(
                 $1::text[], $2::bigint[], $3::text[], $4::text[], $5::text[], $6::text[],
                 $7::int4[], $8::int4[], $9::bool[], $10::bool[], $11::float8[], $12::float8[], $13::int2[]
             )
             ON CONFLICT (osm_type, osm_id) DO UPDATE SET
                 name = EXCLUDED.name,
                 name_norm = EXCLUDED.name_norm,
                 alt_name = EXCLUDED.alt_name,
                 kind = EXCLUDED.kind,
                 elevation_m = EXCLUDED.elevation_m,
                 prominence_m = EXCLUDED.prominence_m,
                 has_wiki = EXCLUDED.has_wiki,
                 is_polish = EXCLUDED.is_polish,
                 lon = EXCLUDED.lon,
                 lat = EXCLUDED.lat,
                 importance = EXCLUDED.importance
             RETURNING id, osm_type, osm_id",
        )
        .bind(&osm_types)
        .bind(&osm_ids)
        .bind(&names)
        .bind(&norms)
        .bind(&alt_names)
        .bind(&kinds)
        .bind(&eles)
        .bind(&proms)
        .bind(&wikis)
        .bind(&polishes)
        .bind(&lons)
        .bind(&lats)
        .bind(&imps)
        .fetch_all(&mut *tx)
        .await?;

        inserted_places += rows.len();

        let id_map: HashMap<(&str, i64), Uuid> = rows
            .iter()
            .map(|row| ((row.osm_type.as_str(), row.osm_id), row.id))
            .collect();

        let mut alias_place_ids: Vec<Uuid> = Vec::with_capacity(chunk.len() * 2);
        let mut alias_norms: Vec<&str> = Vec::with_capacity(chunk.len() * 2);
        let mut alias_primaries: Vec<bool> = Vec::with_capacity(chunk.len() * 2);
        let mut alias_polishes: Vec<bool> = Vec::with_capacity(chunk.len() * 2);

        for rec in chunk {
            if let Some(&pid) = id_map.get(&(rec.base.osm_type, rec.base.osm_id)) {
                for a in &rec.base.aliases {
                    alias_place_ids.push(pid);
                    alias_norms.push(a.alias_norm.as_str());
                    alias_primaries.push(a.is_primary);
                    alias_polishes.push(a.is_polish);
                }
            }
        }

        if !alias_place_ids.is_empty() {
            let res = sqlx::query(
                "INSERT INTO place_aliases (place_id, alias_norm, is_primary, is_polish)
                 SELECT * FROM UNNEST($1::uuid[], $2::text[], $3::bool[], $4::bool[])
                 ON CONFLICT (place_id, alias_norm) DO UPDATE SET
                     is_primary = place_aliases.is_primary OR EXCLUDED.is_primary,
                     is_polish = place_aliases.is_polish OR EXCLUDED.is_polish",
            )
            .bind(&alias_place_ids)
            .bind(&alias_norms)
            .bind(&alias_primaries)
            .bind(&alias_polishes)
            .execute(&mut *tx)
            .await?;

            inserted_aliases += res.rows_affected() as usize;
        }
    }

    tx.commit().await?;
    Ok((inserted_places, inserted_aliases))
}
