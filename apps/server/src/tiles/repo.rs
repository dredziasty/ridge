use sqlx::{FromRow, PgPool};

#[derive(FromRow)]
pub struct ProviderRow {
    pub id: String,
    pub name: String,
    pub group_name: String,
    pub kind: String,
    pub url: String,
    pub tile_size: i16,
    pub max_zoom: i16,
    pub attribution: String,
    pub enabled: bool,
}

pub struct UpsertProviderParams<'a> {
    pub id: &'a str,
    pub name: &'a str,
    pub group_name: &'a str,
    pub kind: &'a str,
    pub url: &'a str,
    pub tile_size: i16,
    pub max_zoom: i16,
    pub attribution: &'a str,
}

pub struct UpdateProviderParams<'a> {
    pub id: &'a str,
    pub name: &'a str,
    pub group_name: &'a str,
    pub kind: &'a str,
    pub url: &'a str,
    pub tile_size: i16,
    pub max_zoom: i16,
    pub attribution: &'a str,
    pub enabled: Option<bool>,
}

pub async fn find_all(db: &PgPool) -> Result<Vec<ProviderRow>, sqlx::Error> {
    sqlx::query_as::<_, ProviderRow>(
        "SELECT id, name, group_name, kind, url, tile_size, max_zoom, attribution, enabled
         FROM basemap_providers
         ORDER BY group_name, name",
    )
    .fetch_all(db)
    .await
}

pub async fn find_all_urls(db: &PgPool) -> Result<Vec<String>, sqlx::Error> {
    sqlx::query_scalar("SELECT url FROM basemap_providers")
        .fetch_all(db)
        .await
}

pub async fn upsert(db: &PgPool, p: &UpsertProviderParams<'_>) -> Result<(), sqlx::Error> {
    sqlx::query(
        "INSERT INTO basemap_providers
         (id, name, group_name, kind, url, tile_size, max_zoom, attribution, enabled)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE)
         ON CONFLICT (id) DO UPDATE SET
             name = EXCLUDED.name,
             group_name = EXCLUDED.group_name,
             kind = EXCLUDED.kind,
             url = EXCLUDED.url,
             tile_size = EXCLUDED.tile_size,
             max_zoom = EXCLUDED.max_zoom,
             attribution = EXCLUDED.attribution,
             enabled = TRUE",
    )
    .bind(p.id)
    .bind(p.name)
    .bind(p.group_name)
    .bind(p.kind)
    .bind(p.url)
    .bind(p.tile_size)
    .bind(p.max_zoom)
    .bind(p.attribution)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn update(
    db: &PgPool,
    p: &UpdateProviderParams<'_>,
) -> Result<Option<ProviderRow>, sqlx::Error> {
    sqlx::query_as::<_, ProviderRow>(
        "UPDATE basemap_providers
         SET name = $2,
             group_name = $3,
             kind = $4,
             url = $5,
             tile_size = $6,
             max_zoom = $7,
             attribution = $8,
             enabled = COALESCE($9, enabled)
         WHERE id = $1
         RETURNING id, name, group_name, kind, url, tile_size, max_zoom, attribution, enabled",
    )
    .bind(p.id)
    .bind(p.name)
    .bind(p.group_name)
    .bind(p.kind)
    .bind(p.url)
    .bind(p.tile_size)
    .bind(p.max_zoom)
    .bind(p.attribution)
    .bind(p.enabled)
    .fetch_optional(db)
    .await
}

pub async fn set_enabled(db: &PgPool, id: &str, enabled: bool) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("UPDATE basemap_providers SET enabled = $1 WHERE id = $2")
        .bind(enabled)
        .bind(id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}

pub async fn delete(db: &PgPool, id: &str) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("DELETE FROM basemap_providers WHERE id = $1")
        .bind(id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}
