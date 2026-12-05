pub mod entity;
mod mutations;
mod queries;

pub use entity::{RoutePhotoCountRow, RoutePhotoRow};
pub use mutations::{
    InsertPhotoParams, MarkReadyParams, UpdatePhotoParams, delete, insert_pending, mark_failed,
    mark_processing, mark_ready, set_job_id, update, update_matched_location,
};
pub use queries::{count_by_route_ids, fetch_stats_summary, find_blob_by_id, list_by_route};
