use super::{LabelOptions, StrokeSegment, font::glyph_strokes};

fn uppercase_polish(text: &str) -> String {
    text.trim()
        .chars()
        .map(|c| match c {
            'ą' => 'Ą',
            'ć' => 'Ć',
            'ę' => 'Ę',
            'ł' => 'Ł',
            'ń' => 'Ń',
            'ó' => 'Ó',
            'ś' => 'Ś',
            'ź' => 'Ź',
            'ż' => 'Ż',
            other => other.to_ascii_uppercase(),
        })
        .collect()
}

fn measure_line_units(text: &str) -> f64 {
    let mut width = 0.0_f64;
    let gap = 0.22_f64;
    let mut first = true;
    for ch in text.chars() {
        let (_, adv) = glyph_strokes(ch);
        if !first {
            width += gap;
        }
        width += f64::from(adv);
        first = false;
    }
    width
}

#[allow(clippy::too_many_arguments)]
fn layout_line(
    text: &str,
    center_x: f64,
    baseline_y: f64,
    height_mm: f64,
    max_width_mm: f64,
    min_stroke_radius_mm: f64,
    mirror_x: bool,
    out: &mut Vec<StrokeSegment>,
) {
    let upper = uppercase_polish(text);
    if upper.is_empty() {
        return;
    }

    let units = measure_line_units(&upper);
    if units <= 1e-6 {
        return;
    }

    let scale = (max_width_mm / (units * height_mm)).min(1.0);
    let h = height_mm * scale;
    let total_w = units * h;
    let start_x = center_x - total_w * 0.5;
    let radius = (h * 0.095).max(min_stroke_radius_mm);
    let gap = 0.22 * h;

    let mut cursor_x = start_x;
    for ch in upper.chars() {
        let (strokes, adv) = glyph_strokes(ch);
        for &(p0, p1) in strokes {
            let mut ax = cursor_x + f64::from(p0[0]) * h;
            let ay = baseline_y + f64::from(p0[1]) * h;
            let mut bx = cursor_x + f64::from(p1[0]) * h;
            let by = baseline_y + f64::from(p1[1]) * h;

            if mirror_x {
                ax = 2.0 * center_x - ax;
                bx = 2.0 * center_x - bx;
            }

            out.push(StrokeSegment {
                a: [ax, ay],
                b: [bx, by],
                radius,
            });
        }
        cursor_x += f64::from(adv) * h + gap;
    }
}

/// Layouts title + optional subtitle into centered stroke segments within a target box.
#[allow(clippy::too_many_arguments)]
pub(crate) fn layout_label_strokes(
    label: &LabelOptions,
    center_x: f64,
    center_y: f64,
    max_width_mm: f64,
    max_height_mm: f64,
    min_stroke_radius_mm: f64,
    mirror_x: bool,
) -> Vec<StrokeSegment> {
    let title = label.title.trim();
    let subtitle = label.subtitle.trim();
    let mut strokes = Vec::new();

    match (!title.is_empty(), !subtitle.is_empty()) {
        (true, true) => {
            let sub_ratio = 0.64;
            let gap_ratio = 0.42;
            let total_h = label.font_size_mm * (1.0 + sub_ratio + gap_ratio);
            let fit = (max_height_mm / total_h).min(1.0);
            let title_h = label.font_size_mm * fit;
            let sub_h = title_h * sub_ratio;
            let gap = title_h * gap_ratio;
            let block_h = title_h + gap + sub_h;
            let sub_y = center_y - block_h * 0.5;
            let title_y = sub_y + sub_h + gap;

            layout_line(
                title,
                center_x,
                title_y,
                title_h,
                max_width_mm,
                min_stroke_radius_mm,
                mirror_x,
                &mut strokes,
            );
            layout_line(
                subtitle,
                center_x,
                sub_y,
                sub_h,
                max_width_mm,
                min_stroke_radius_mm * 0.88,
                mirror_x,
                &mut strokes,
            );
        }
        (true, false) => {
            let h = label.font_size_mm.min(max_height_mm);
            layout_line(
                title,
                center_x,
                center_y - h * 0.5,
                h,
                max_width_mm,
                min_stroke_radius_mm,
                mirror_x,
                &mut strokes,
            );
        }
        (false, true) => {
            let h = (label.font_size_mm * 0.78).min(max_height_mm);
            layout_line(
                subtitle,
                center_x,
                center_y - h * 0.5,
                h,
                max_width_mm,
                min_stroke_radius_mm,
                mirror_x,
                &mut strokes,
            );
        }
        (false, false) => {}
    }

    strokes
}
