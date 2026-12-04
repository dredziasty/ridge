use super::{
    mount::{MountPlan, MountType},
    options::InlayOptions,
    shape::{self, BaseShape, SQRT3_HALF},
};
use crate::{LabelPlacement, text};

pub(super) struct BottomLabelResult {
    pub field: Option<Vec<f64>>,
    pub mount_overlap: bool,
    pub omitted: bool,
    pub clipped_ratio: f64,
}

#[allow(clippy::too_many_arguments)]
pub(super) fn build_bottom_label_field(
    cols: usize,
    rows: usize,
    width_mm: f64,
    depth_mm: f64,
    step_x_mm: f64,
    step_y_mm: f64,
    options: &InlayOptions,
    mount_type: MountType,
    mount_plan: &MountPlan,
    f_footprint: Option<&[f64]>,
) -> BottomLabelResult {
    if !options.label.has_text() || options.label.placement != LabelPlacement::BottomDeboss {
        return BottomLabelResult {
            field: None,
            mount_overlap: false,
            omitted: false,
            clipped_ratio: 0.0,
        };
    }

    let cx = width_mm * 0.5;
    let cy = depth_mm * 0.5;
    let cell = step_x_mm.max(step_y_mm);
    let use_magnet = mount_plan.active;

    let south_edge = match options.shape {
        BaseShape::Rectangle => 0.0,
        BaseShape::RoundedRect => cell * 1.1,
        BaseShape::Circle => cy - (cx.min(cy) - cell * 1.1),
        BaseShape::Hexagon => cy - (cx.min(cy) - cell * 1.1) * SQRT3_HALF,
    };

    let (box_cy, max_h, max_w) = match (use_magnet, mount_type, mount_plan.occupied_y_bounds) {
        (true, MountType::MagnetCenter | MountType::Keyhole, Some((min_y, _))) => {
            let y_bot = south_edge + 4.5;
            let y_top = min_y - 2.8;
            let avail_h = y_top - y_bot;
            let width_factor = match options.shape {
                BaseShape::Circle => 0.56,
                BaseShape::Hexagon => 0.52,
                _ => 0.78,
            };
            ((y_bot + y_top) * 0.5, avail_h.max(0.0), width_mm * width_factor)
        }
        (true, MountType::MagnetDual, _) if width_mm >= depth_mm => {
            let y_bot = south_edge + 4.5;
            let y_top = mount_plan
                .occupied_y_bounds
                .map_or(cy, |(min_y, _)| min_y - 2.5);
            let avail_h = y_top - y_bot;
            let width_factor = match options.shape {
                BaseShape::Circle => 0.56,
                BaseShape::Hexagon => 0.52,
                _ => 0.78,
            };
            ((y_bot + y_top) * 0.5, avail_h.max(0.0), width_mm * width_factor)
        }
        (true, MountType::MagnetDual | MountType::MagnetQuad, _) => {
            let width_factor = match options.shape {
                BaseShape::Circle => 0.60,
                BaseShape::Hexagon => 0.56,
                _ => 0.72,
            };
            (cy, depth_mm * 0.30, width_mm * width_factor)
        }
        _ => {
            let width_factor = match options.shape {
                BaseShape::Circle => 0.68,
                BaseShape::Hexagon => 0.64,
                _ => 0.82,
            };
            (cy, depth_mm * 0.35, width_mm * width_factor)
        }
    };

    if max_h < 4.0 || max_w < 16.0 {
        return BottomLabelResult {
            field: None,
            mount_overlap: use_magnet,
            omitted: true,
            clipped_ratio: 0.0,
        };
    }

    let mut mount_overlap = false;
    let has_title = !options.label.title.trim().is_empty();
    let has_sub = !options.label.subtitle.trim().is_empty();
    let desired_h = match (has_title, has_sub) {
        (true, true) => options.label.font_size_mm * 2.06,
        (true, false) => options.label.font_size_mm,
        (false, true) => options.label.font_size_mm * 0.78,
        (false, false) => 0.0,
    };
    if use_magnet && desired_h > 0.0 && max_h < desired_h * 0.55 {
        mount_overlap = true;
    }

    // Mirror X so flipping the magnet upside down reads left-to-right
    let strokes = text::layout_label_strokes(
        &options.label,
        cx,
        box_cy,
        max_w,
        max_h,
        cell * 0.72,
        true,
    );
    if strokes.is_empty() {
        return BottomLabelResult {
            field: None,
            mount_overlap,
            omitted: false,
            clipped_ratio: 0.0,
        };
    }

    let mut f_text = text::rasterize_strokes_sdf(cols, rows, step_x_mm, step_y_mm, &strokes);
    let mut blocked_border = vec![false; cols * rows];
    let mut blocked_mount = vec![false; cols * rows];

    for r in 0..rows {
        for c in 0..cols {
            if r == 0 || r == rows - 1 || c == 0 || c == cols - 1 {
                blocked_border[r * cols + c] = true;
            }
        }
    }
    if let Some(fp) = f_footprint {
        let excl = shape::mark_footprint_excluded_corners(cols, rows, fp);
        for (b, e) in blocked_border.iter_mut().zip(excl) {
            *b |= e;
        }
    }
    if use_magnet {
        let mount_field = mount_plan
            .f_keyhole_cavity
            .as_deref()
            .unwrap_or(&mount_plan.f_opening);
        for r in 0..(rows - 1) {
            for c in 0..(cols - 1) {
                let i0 = r * cols + c;
                let i1 = i0 + 1;
                let i2 = (r + 1) * cols + c + 1;
                let i3 = (r + 1) * cols + c;
                if mount_field[i0] < 0.0
                    || mount_field[i1] < 0.0
                    || mount_field[i2] < 0.0
                    || mount_field[i3] < 0.0
                {
                    blocked_mount[i0] = true;
                    blocked_mount[i1] = true;
                    blocked_mount[i2] = true;
                    blocked_mount[i3] = true;
                }
            }
        }
    }

    let mut total_inside = 0_usize;
    let mut clipped_by_mount = 0_usize;
    let mut clipped_any = 0_usize;
    let mut has_any_inside = false;
    for ((val, &b_border), &b_mount) in f_text
        .iter_mut()
        .zip(&blocked_border)
        .zip(&blocked_mount)
    {
        let is_inside = *val < 0.0;
        if is_inside {
            total_inside += 1;
        }
        if b_border || b_mount {
            if is_inside {
                clipped_any += 1;
                if b_mount {
                    clipped_by_mount += 1;
                }
            }
            *val = val.max(0.5);
        } else if is_inside {
            has_any_inside = true;
        }
    }

    let mut clipped_ratio = 0.0_f64;
    if total_inside > 0 {
        clipped_ratio = clipped_any as f64 / total_inside as f64;
        if clipped_by_mount > 0 || clipped_ratio > 0.08 {
            mount_overlap = true;
        }
    }

    if !has_any_inside {
        BottomLabelResult {
            field: None,
            mount_overlap: true,
            omitted: true,
            clipped_ratio,
        }
    } else {
        BottomLabelResult {
            field: Some(f_text),
            mount_overlap,
            omitted: false,
            clipped_ratio,
        }
    }
}
