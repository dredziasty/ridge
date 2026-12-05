mod crud;
mod stats;
mod upload;

pub use crud::{
    PhotoVariant, delete_photo, get_photo_blob, list_photo_counts, list_route_photos,
    rematch_route_photos, update_photo,
};
pub use stats::get_photo_storage_summary;
pub use upload::{UploadPhotoDeps, UploadPhotoInput, upload_photo};

use crate::{photos::error::PhotoError, storage::PhotoStorage};

const MAX_FILENAME_CHARS: usize = 160;

pub(crate) async fn cleanup_keys(storage: &dyn PhotoStorage, keys: &[String]) {
    for key in keys {
        if key.is_empty() {
            continue;
        }
        if let Err(err) = storage.delete(key).await {
            tracing::warn!(error = %err, key = %key, "Failed to delete photo blob");
        }
    }
}

pub(super) fn validate_coords(
    lon: Option<f64>,
    lat: Option<f64>,
) -> Result<Option<(f64, f64)>, PhotoError> {
    match (lon, lat) {
        (None, None) => Ok(None),
        (Some(lon), Some(lat)) => {
            if !lon.is_finite()
                || !lat.is_finite()
                || !(-180.0..=180.0).contains(&lon)
                || !(-90.0..=90.0).contains(&lat)
            {
                return Err(PhotoError::InvalidInput("Invalid GPS coordinates".into()));
            }
            Ok(Some((lon, lat)))
        }
        _ => Err(PhotoError::InvalidInput(
            "Both lon and lat must be provided together".into(),
        )),
    }
}

pub(super) fn sanitize_filename(raw: &str) -> String {
    let base = raw.rsplit(['/', '\\']).next().unwrap_or("").trim();
    base.chars()
        .filter(|c| !c.is_control() && *c != '"' && *c != ';')
        .take(MAX_FILENAME_CHARS)
        .collect()
}
