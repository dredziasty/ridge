use super::{
    context::InlayContext,
    shape::{BaseShape, SQRT3_HALF},
};
use crate::{LabelPlacement, MaterialMesh, mesh::append_watertight_box, text};

struct PlaqueLayout {
    x0: f64,
    x1: f64,
    y0: f64,
    y1: f64,
    plaque_z: f64,
    plaque_depth: f64,
}

fn compute_front_plaque_layout(ctx: &InlayContext) -> Option<PlaqueLayout> {
    if !ctx.label.has_text() || ctx.label.placement != LabelPlacement::FrontPlaque {
        return None;
    }

    let has_both = !ctx.label.title.trim().is_empty() && !ctx.label.subtitle.trim().is_empty();
    let plaque_depth = if has_both {
        (ctx.label.font_size_mm * 2.25 + 4.5).clamp(13.0, 26.0)
    } else {
        (ctx.label.font_size_mm * 1.45 + 4.5).clamp(9.5, 20.0)
    };

    let cell = ctx.step_x_mm.max(ctx.step_y_mm);
    let cx = ctx.width_mm * 0.5;
    let cy = ctx.depth_mm * 0.5;
    let (plaque_width, south_join_y) = match ctx.shape {
        BaseShape::Rectangle => (ctx.width_mm, 0.0),
        BaseShape::RoundedRect => (ctx.width_mm * 0.86, cell * 1.1),
        BaseShape::Circle => (ctx.width_mm * 0.64, cy - (cx.min(cy) - cell * 1.1)),
        BaseShape::Hexagon => (
            ctx.width_mm * 0.54,
            cy - (cx.min(cy) - cell * 1.1) * SQRT3_HALF,
        ),
    };

    let x0 = cx - plaque_width * 0.5;
    let x1 = cx + plaque_width * 0.5;
    let y0 = south_join_y - plaque_depth;
    let y1 = south_join_y + if ctx.shape == BaseShape::Rectangle { 0.4 } else { 2.5 };
    let plaque_z = (ctx.effective_base_mm * 0.88)
        .max(3.0)
        .min(ctx.effective_base_mm);

    Some(PlaqueLayout {
        x0,
        x1,
        y0,
        y1,
        plaque_z,
        plaque_depth,
    })
}

fn append_plaque_common(
    base_mesh: &mut MaterialMesh,
    label_mesh: Option<&mut MaterialMesh>,
    ctx: &InlayContext,
) -> f64 {
    let Some(layout) = compute_front_plaque_layout(ctx) else {
        return 0.0;
    };

    append_watertight_box(
        base_mesh,
        layout.x0 as f32,
        layout.x1 as f32,
        layout.y0 as f32,
        layout.y1 as f32,
        0.0,
        layout.plaque_z as f32,
    );

    let center_x = (layout.x0 + layout.x1) * 0.5;
    let center_y = layout.y0 + layout.plaque_depth * 0.5;
    let strokes = text::layout_label_strokes(
        &ctx.label,
        center_x,
        center_y,
        (layout.x1 - layout.x0 - 6.0).max(10.0),
        (layout.plaque_depth - 3.0).max(4.0),
        0.42,
        false,
    );

    let (target_mesh, text_z_bot) = match label_mesh {
        Some(lbl) => (lbl, layout.plaque_z as f32),
        None => (base_mesh, (layout.plaque_z - 0.15).max(0.2) as f32),
    };

    text::append_extruded_strokes_in_box(
        target_mesh,
        &strokes,
        layout.x0,
        layout.x1,
        layout.y0,
        layout.y0 + layout.plaque_depth,
        text_z_bot,
        (layout.plaque_z + ctx.label.depth_mm) as f32,
    );
    layout.plaque_depth
}

pub(super) fn append_front_plaque_single(mesh: &mut MaterialMesh, ctx: &InlayContext) -> f64 {
    append_plaque_common(mesh, None, ctx)
}

pub(super) fn append_front_plaque_split(
    base_mesh: &mut MaterialMesh,
    label_mesh: &mut MaterialMesh,
    ctx: &InlayContext,
) -> f64 {
    append_plaque_common(base_mesh, Some(label_mesh), ctx)
}
