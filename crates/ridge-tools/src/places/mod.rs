pub mod aliases;
pub mod classify;
pub mod db;
pub mod dedup;
pub mod model;
pub mod normalize;
pub mod scoring;

#[cfg(test)]
mod tests;

pub use classify::classify_element;
pub use db::import_records_to_db;
pub use dedup::{centroid_from_node_ids, deduplicate_records};
pub use model::{AliasEntry, PendingRelation, PendingWay, PlaceBase, PlaceRecord};
