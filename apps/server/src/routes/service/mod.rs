mod crud;
mod export;
mod mapper;
mod mutations;
mod prints;
mod shares;
mod stats;
mod stats_sections;
mod thumbnail;

#[cfg(test)]
mod tests;

pub use crud::{
    check_access, copy_route, create_route, get_route, get_track_for_matching,
    list_accessible_route_ids, list_route_geometries, list_route_member_ids, list_routes,
};
pub use export::{
    export_route_3mf, export_route_bundle, export_route_dem, export_route_inlay_part,
    find_route_places, sample_ephemeral_terrain,
};
pub use mutations::{
    claim_orphan_routes, delete_route, refresh_route_elevation, update_route_geometry,
    update_route_meta,
};
pub use prints::{create_route_print, delete_route_print, list_route_prints, save_studio_config};
pub use shares::{delete_route_share, leave_shared_route, list_route_shares, upsert_route_share};
pub use stats::{get_route_stats, set_route_stats_exclusion};

pub(super) async fn notify_route_members_changed(
    db: &sqlx::PgPool,
    realtime: &crate::realtime::RealtimeHub,
    route_id: uuid::Uuid,
    kind: crate::realtime::RouteChangeKind,
    actor_user_id: uuid::Uuid,
    origin_client_id: Option<&str>,
) {
    if let Ok(members) = super::repo::find_route_member_ids(db, route_id).await
        && !members.is_empty()
    {
        realtime.publish_excluding(
            crate::realtime::EventAudience::Users(members),
            origin_client_id,
            &crate::realtime::RouteChangedEvent::new(route_id, kind, actor_user_id),
        );
    }
}
