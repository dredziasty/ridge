use super::entity::{
    InsertArtifactParams, InsertReleaseParams, MobileReleaseArtifactRow, MobileReleaseRow,
};
use sqlx::{PgPool, Postgres, Transaction};
use uuid::Uuid;

pub async fn find_latest_release(
    db: &PgPool,
    platform: &str,
) -> Result<Option<MobileReleaseRow>, sqlx::Error> {
    sqlx::query_as::<_, MobileReleaseRow>(
        r#"
        SELECT r.id, r.platform, r.version_name, r.version_code, r.changelog,
               COALESCE(NULLIF(TRIM(u.display_name), ''), u.username) AS published_by_name,
               r.published_at
        FROM mobile_releases r
        LEFT JOIN users u ON u.id = r.published_by
        WHERE r.platform = $1
          AND EXISTS (
              SELECT 1 FROM mobile_release_artifacts a WHERE a.release_id = r.id
          )
        ORDER BY r.version_code DESC
        LIMIT 1
        "#,
    )
    .bind(platform)
    .fetch_optional(db)
    .await
}

pub async fn list_releases(
    db: &PgPool,
    platform: Option<&str>,
    limit: i64,
) -> Result<Vec<MobileReleaseRow>, sqlx::Error> {
    sqlx::query_as::<_, MobileReleaseRow>(
        r#"
        SELECT r.id, r.platform, r.version_name, r.version_code, r.changelog,
               COALESCE(NULLIF(TRIM(u.display_name), ''), u.username) AS published_by_name,
               r.published_at
        FROM mobile_releases r
        LEFT JOIN users u ON u.id = r.published_by
        WHERE ($1::TEXT IS NULL OR r.platform = $1)
        ORDER BY r.version_code DESC, r.published_at DESC
        LIMIT $2
        "#,
    )
    .bind(platform)
    .bind(limit)
    .fetch_all(db)
    .await
}

pub async fn find_release_by_id(
    db: &PgPool,
    release_id: Uuid,
) -> Result<Option<MobileReleaseRow>, sqlx::Error> {
    sqlx::query_as::<_, MobileReleaseRow>(
        r#"
        SELECT r.id, r.platform, r.version_name, r.version_code, r.changelog,
               COALESCE(NULLIF(TRIM(u.display_name), ''), u.username) AS published_by_name,
               r.published_at
        FROM mobile_releases r
        LEFT JOIN users u ON u.id = r.published_by
        WHERE r.id = $1
        "#,
    )
    .bind(release_id)
    .fetch_optional(db)
    .await
}

pub async fn list_artifacts_for_releases(
    db: &PgPool,
    release_ids: &[Uuid],
) -> Result<Vec<MobileReleaseArtifactRow>, sqlx::Error> {
    if release_ids.is_empty() {
        return Ok(Vec::new());
    }
    sqlx::query_as::<_, MobileReleaseArtifactRow>(
        r#"
        SELECT id, release_id, abi, file_name, storage_key, size_bytes, sha256, mime_type, uploaded_at
        FROM mobile_release_artifacts
        WHERE release_id = ANY($1)
        ORDER BY CASE abi
            WHEN 'arm64-v8a' THEN 0
            WHEN 'universal' THEN 1
            WHEN 'armeabi-v7a' THEN 2
            ELSE 3
        END, uploaded_at ASC
        "#,
    )
    .bind(release_ids)
    .fetch_all(db)
    .await
}

pub async fn find_artifact(
    db: &PgPool,
    release_id: Uuid,
    artifact_id: Uuid,
) -> Result<Option<MobileReleaseArtifactRow>, sqlx::Error> {
    sqlx::query_as::<_, MobileReleaseArtifactRow>(
        r#"
        SELECT id, release_id, abi, file_name, storage_key, size_bytes, sha256, mime_type, uploaded_at
        FROM mobile_release_artifacts
        WHERE release_id = $1 AND id = $2
        "#,
    )
    .bind(release_id)
    .bind(artifact_id)
    .fetch_optional(db)
    .await
}

pub async fn count_release_artifacts(
    db: &PgPool,
    release_id: Uuid,
) -> Result<i64, sqlx::Error> {
    sqlx::query_scalar::<_, i64>(
        "SELECT COUNT(*) FROM mobile_release_artifacts WHERE release_id = $1",
    )
    .bind(release_id)
    .fetch_one(db)
    .await
}

pub async fn insert_release_tx(
    tx: &mut Transaction<'_, Postgres>,
    params: &InsertReleaseParams<'_>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        r#"
        INSERT INTO mobile_releases (id, platform, version_name, version_code, changelog, published_by)
        VALUES ($1, $2, $3, $4, $5, $6)
        "#,
    )
    .bind(params.id)
    .bind(params.platform)
    .bind(params.version_name)
    .bind(params.version_code)
    .bind(params.changelog)
    .bind(params.published_by)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

pub async fn insert_artifact_tx(
    tx: &mut Transaction<'_, Postgres>,
    params: &InsertArtifactParams<'_>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        r#"
        INSERT INTO mobile_release_artifacts
            (id, release_id, abi, file_name, storage_key, size_bytes, sha256, mime_type)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        "#,
    )
    .bind(params.id)
    .bind(params.release_id)
    .bind(params.abi)
    .bind(params.file_name)
    .bind(params.storage_key)
    .bind(params.size_bytes)
    .bind(params.sha256)
    .bind(params.mime_type)
    .execute(&mut **tx)
    .await?;
    Ok(())
}

pub async fn insert_artifact(
    db: &PgPool,
    params: &InsertArtifactParams<'_>,
) -> Result<(), sqlx::Error> {
    sqlx::query(
        r#"
        INSERT INTO mobile_release_artifacts
            (id, release_id, abi, file_name, storage_key, size_bytes, sha256, mime_type)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        "#,
    )
    .bind(params.id)
    .bind(params.release_id)
    .bind(params.abi)
    .bind(params.file_name)
    .bind(params.storage_key)
    .bind(params.size_bytes)
    .bind(params.sha256)
    .bind(params.mime_type)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn update_changelog(
    db: &PgPool,
    release_id: Uuid,
    changelog: &str,
) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("UPDATE mobile_releases SET changelog = $2 WHERE id = $1")
        .bind(release_id)
        .bind(changelog)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}

pub async fn delete_release(db: &PgPool, release_id: Uuid) -> Result<bool, sqlx::Error> {
    let result = sqlx::query("DELETE FROM mobile_releases WHERE id = $1")
        .bind(release_id)
        .execute(db)
        .await?;
    Ok(result.rows_affected() > 0)
}

pub async fn delete_artifact(
    db: &PgPool,
    release_id: Uuid,
    artifact_id: Uuid,
) -> Result<bool, sqlx::Error> {
    let result =
        sqlx::query("DELETE FROM mobile_release_artifacts WHERE release_id = $1 AND id = $2")
            .bind(release_id)
            .bind(artifact_id)
            .execute(db)
            .await?;
    Ok(result.rows_affected() > 0)
}
