use super::projection::{DemCropParams, LocalProjection};
use crate::routes::error::RouteError;
use ridge_stl::{InlayOptions, StlError};

pub(super) fn project_peak_markers(options: &mut InlayOptions, proj: &LocalProjection) {
    if !options.peak_markers.enabled || options.peak_markers.points_geo.is_empty() {
        return;
    }
    options.peak_markers.points_local_m = options
        .peak_markers
        .points_geo
        .iter()
        .map(|geo| proj.project(geo.lon, geo.lat))
        .collect();
}

pub(super) fn crop_from_options(options: &InlayOptions) -> DemCropParams {
    DemCropParams {
        margin_pct: options.margin_pct,
        rotation_deg: options.rotation_deg,
        offset_x_pct: options.offset_x_pct,
        offset_y_pct: options.offset_y_pct,
        square_crop: options.effective_square_crop(),
    }
}

pub(super) fn stl_err(error: StlError) -> RouteError {
    match error {
        StlError::InvalidInput(msg) => RouteError::InvalidInput(msg),
        StlError::Export(msg) => RouteError::Internal(msg),
    }
}

pub(super) fn sanitize_filename(name: &str) -> String {
    let mut out = String::new();
    let mut prev_dash = false;

    for ch in name.chars() {
        let mapped = match ch {
            'ą' | 'Ą' => Some('a'),
            'ć' | 'Ć' => Some('c'),
            'ę' | 'Ę' => Some('e'),
            'ł' | 'Ł' => Some('l'),
            'ń' | 'Ń' => Some('n'),
            'ó' | 'Ó' => Some('o'),
            'ś' | 'Ś' => Some('s'),
            'ź' | 'Ź' | 'ż' | 'Ż' => Some('z'),
            c if c.is_ascii_alphanumeric() => Some(c.to_ascii_lowercase()),
            _ => None,
        };

        if let Some(c) = mapped {
            out.push(c);
            prev_dash = false;
        } else if !prev_dash && !out.is_empty() {
            out.push('-');
            prev_dash = true;
        }
    }

    let trimmed = out.trim_matches('-');
    if trimmed.is_empty() {
        "ridge-route".into()
    } else {
        trimmed.chars().take(64).collect()
    }
}
