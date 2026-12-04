use super::{context::InlayContext, options::InlayOptions};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct DfmMetrics {
    /// Actual minimum solid wall thickness (mm) between top of mount pocket(s)
    /// and lowest surface directly above them (groove floor or terrain). `None` if no active mount.
    pub min_wall_above_mount_mm: Option<f64>,
    /// Nominal wall thickness (mm) implied by user's requested `base_mm` before safety auto-thickening.
    pub requested_wall_above_mount_mm: Option<f64>,
    /// True when the generator had to raise `effective_base_mm` above user's `options.base_mm`.
    pub base_auto_thickened: bool,
    /// Actual base thickness used by the generator (mm).
    pub effective_base_mm: f64,
    /// True if the route groove passes directly over any bottom mount pocket.
    pub groove_over_mount: bool,
    /// True if `bottom_deboss` text overlapped the mount recess or footprint border.
    pub label_mount_overlap: bool,
    /// True if `bottom_deboss` was enabled with text but could not fit at all.
    pub label_bottom_omitted: bool,
    /// Fraction `[0..1]` of bottom label interior samples clipped by mount or footprint border.
    pub label_clipped_ratio: f64,
    /// Requested insert width (mm).
    pub insert_width_mm: f64,
    /// Requested radial clearance per side (mm).
    pub clearance_mm: f64,
    /// Total model height including terrain / insert (mm).
    pub total_height_mm: f64,
    /// Terrain relief height above `effective_base_mm` (mm).
    pub relief_height_mm: f64,
    /// Maximum local terrain slope angle in degrees (detects very steep/thin spires at high `z_scale`).
    pub max_slope_deg: f64,
    /// Number of mount pockets placed inside footprint vs requested by `mount_type`.
    pub mount_pockets_placed: u8,
    pub mount_pockets_requested: u8,
}

pub(crate) fn compute_dfm_metrics(
    ctx: &InlayContext,
    options: &InlayOptions,
    total_height_mm: f64,
) -> DfmMetrics {
    let mut min_wall_above_mount_mm: Option<f64> = None;
    let mut groove_over_mount = false;

    if ctx.use_magnet {
        let mount_field = ctx.f_keyhole_cavity.as_deref().unwrap_or(&ctx.f_magnet);
        let mut min_top_z = f64::INFINITY;
        for i in 0..(ctx.cols * ctx.rows) {
            if mount_field[i] < 0.0 {
                let top_z = if ctx.f_groove[i] < 0.0 {
                    groove_over_mount = true;
                    ctx.groove_floor_mm
                } else {
                    ctx.z_terrain[i]
                };
                if top_z < min_top_z {
                    min_top_z = top_z;
                }
            }
        }
        if min_top_z.is_finite() {
            min_wall_above_mount_mm = Some(round3(min_top_z - ctx.magnet_depth_mm));
        }
    }

    let mut max_grad = 0.0_f64;
    let inv_2dx = 1.0 / (2.0 * ctx.step_x_mm.max(1e-6));
    let inv_2dy = 1.0 / (2.0 * ctx.step_y_mm.max(1e-6));
    for r in 1..(ctx.rows - 1) {
        for c in 1..(ctx.cols - 1) {
            let idx = r * ctx.cols + c;
            if let Some(ref fp) = ctx.f_footprint
                && fp[idx] >= 0.0
            {
                continue;
            }
            let dzdx = (ctx.z_terrain[idx + 1] - ctx.z_terrain[idx - 1]) * inv_2dx;
            let dzdy =
                (ctx.z_terrain[idx + ctx.cols] - ctx.z_terrain[idx - ctx.cols]) * inv_2dy;
            let g = dzdx.hypot(dzdy);
            if g > max_grad {
                max_grad = g;
            }
        }
    }
    let max_slope_deg = round1(max_grad.atan().to_degrees());
    let relief_height_mm = round2((ctx.max_terrain_z - ctx.effective_base_mm).max(0.0));

    DfmMetrics {
        min_wall_above_mount_mm,
        requested_wall_above_mount_mm: ctx.requested_wall_above_mount_mm.map(round3),
        base_auto_thickened: ctx.base_auto_thickened,
        effective_base_mm: round2(ctx.effective_base_mm),
        groove_over_mount,
        label_mount_overlap: ctx.label_mount_overlap,
        label_bottom_omitted: ctx.label_bottom_omitted,
        label_clipped_ratio: round3(ctx.label_clipped_ratio),
        insert_width_mm: round2(options.insert_width_mm),
        clearance_mm: round3(options.clearance_mm),
        total_height_mm: round2(total_height_mm),
        relief_height_mm,
        max_slope_deg,
        mount_pockets_placed: ctx.mount_pockets_placed,
        mount_pockets_requested: ctx.mount_pockets_requested,
    }
}

#[inline]
fn round1(v: f64) -> f64 {
    (v * 10.0).round() / 10.0
}

#[inline]
fn round2(v: f64) -> f64 {
    (v * 100.0).round() / 100.0
}

#[inline]
fn round3(v: f64) -> f64 {
    (v * 1000.0).round() / 1000.0
}
