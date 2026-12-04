use super::{
    dto::{AdminUserDto, DbStatsDto, DbTableStat},
    error::AdminError,
    repo,
};
use crate::auth;
use sqlx::PgPool;
use uuid::Uuid;

pub async fn get_db_stats(db: &PgPool) -> Result<DbStatsDto, AdminError> {
    let overview = repo::fetch_db_overview(db).await?;
    let rows = repo::fetch_db_tables(db).await?;

    let mut tables_bytes = 0i64;
    let mut indexes_bytes = 0i64;
    let mut total_rows_estimate = 0i64;

    let tables = rows
        .into_iter()
        .map(|r| {
            tables_bytes += r.table_bytes;
            indexes_bytes += r.index_bytes;
            total_rows_estimate += r.row_estimate;
            DbTableStat {
                name: r.name,
                total_bytes: r.total_bytes,
                table_bytes: r.table_bytes,
                index_bytes: r.index_bytes,
                row_estimate: r.row_estimate,
            }
        })
        .collect();

    Ok(DbStatsDto {
        database_name: overview.database_name,
        total_bytes: overview.total_bytes,
        tables_bytes,
        indexes_bytes,
        total_rows_estimate,
        tables,
    })
}

pub async fn list_users(db: &PgPool) -> Result<Vec<AdminUserDto>, AdminError> {
    let rows = repo::list_users(db).await?;

    let items = rows
        .into_iter()
        .map(|r| AdminUserDto {
            id: r.id.to_string(),
            username: r.username,
            display_name: r.display_name,
            role: r.role,
            is_active: r.is_active,
            route_count: r.route_count,
            active_sessions: r.active_sessions,
            created_at: r.created_at.to_rfc3339(),
            last_login_at: r.last_login_at.map(|dt| dt.to_rfc3339()),
        })
        .collect();

    Ok(items)
}

pub async fn update_user_active(
    db: &PgPool,
    admin_id: Uuid,
    target_id: Uuid,
    is_active: bool,
) -> Result<(), AdminError> {
    if target_id == admin_id && !is_active {
        return Err(AdminError::SelfDeactivation);
    }

    let updated = repo::set_user_active(db, target_id, is_active).await?;
    if !updated {
        return Err(AdminError::UserNotFound);
    }

    Ok(())
}

pub async fn revoke_user_sessions(db: &PgPool, target_id: Uuid) -> Result<(), AdminError> {
    let exists = repo::user_exists(db, target_id).await?;
    if !exists {
        return Err(AdminError::UserNotFound);
    }

    auth::service::revoke_all_user_sessions(db, target_id).await?;
    Ok(())
}
