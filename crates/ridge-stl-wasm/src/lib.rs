mod export;
#[cfg(test)]
mod tests;

use export::{
    decode_inputs, decode_water_mask, export_3mf_bytes, export_bundle_zip_bytes,
    export_part_stl_bytes, parse_color_options, parse_inlay_options,
};
use ridge_stl::{
    InlayModel, MultiColorInlayModel, build_inlay_model, build_multicolor_inlay_model,
    generate_tolerance_test_stl,
};
use wasm_bindgen::prelude::*;

macro_rules! impl_preview_result {
    ($ty:ident { $($extra:item)* }) => {
        #[wasm_bindgen]
        impl $ty {
            #[wasm_bindgen(getter)]
            pub fn width_mm(&self) -> f64 {
                self.model.dimensions_mm[0]
            }

            #[wasm_bindgen(getter)]
            pub fn depth_mm(&self) -> f64 {
                self.model.dimensions_mm[1]
            }

            #[wasm_bindgen(getter)]
            pub fn height_mm(&self) -> f64 {
                self.model.dimensions_mm[2]
            }

            #[wasm_bindgen(getter)]
            pub fn groove_floor_mm(&self) -> f64 {
                self.model.groove_floor_mm
            }

            #[wasm_bindgen(getter)]
            pub fn insert_height_mm(&self) -> f64 {
                self.model.insert_height_mm
            }

            #[wasm_bindgen(getter)]
            pub fn base_volume_mm3(&self) -> f64 {
                self.model.base_volume_mm3
            }

            #[wasm_bindgen(getter)]
            pub fn insert_volume_mm3(&self) -> f64 {
                self.model.insert_volume_mm3
            }

            #[wasm_bindgen(getter)]
            pub fn min_elevation_m(&self) -> f64 {
                self.model.min_elevation_m
            }

            #[wasm_bindgen(getter)]
            pub fn max_elevation_m(&self) -> f64 {
                self.model.max_elevation_m
            }

            #[wasm_bindgen(getter)]
            pub fn insert_triangles(&self) -> u32 {
                self.model.insert.triangle_count
            }

            #[wasm_bindgen(getter)]
            pub fn dfm_json(&self) -> String {
                serde_json::to_string(&self.model.dfm).unwrap_or_else(|_| "{}".into())
            }

            pub fn take_insert_positions(&mut self) -> Vec<f32> {
                std::mem::take(&mut self.model.insert.positions)
            }

            pub fn take_insert_normals(&mut self) -> Vec<f32> {
                std::mem::take(&mut self.model.insert.normals)
            }

            $($extra)*
        }
    };
}

#[wasm_bindgen]
pub struct InlayPreviewResult {
    model: InlayModel,
}

impl_preview_result!(InlayPreviewResult {
    #[wasm_bindgen(getter)]
    pub fn base_triangles(&self) -> u32 {
        self.model.base.triangle_count
    }

    pub fn take_base_positions(&mut self) -> Vec<f32> {
        std::mem::take(&mut self.model.base.positions)
    }

    pub fn take_base_normals(&mut self) -> Vec<f32> {
        std::mem::take(&mut self.model.base.normals)
    }
});

#[wasm_bindgen]
pub struct MultiColorInlayPreviewResult {
    model: MultiColorInlayModel,
}

impl_preview_result!(MultiColorInlayPreviewResult {
    #[wasm_bindgen(getter)]
    pub fn total_triangles(&self) -> u32 {
        self.model.total_triangles
    }

    pub fn base_triangle_count(&self, material_id: u8) -> u32 {
        match material_id as usize {
            i if i < 4 => self.model.base_parts[i].triangle_count,
            _ => 0,
        }
    }

    pub fn take_base_positions(&mut self, material_id: u8) -> Vec<f32> {
        match material_id as usize {
            i if i < 4 => std::mem::take(&mut self.model.base_parts[i].positions),
            _ => Vec::new(),
        }
    }

    pub fn take_base_normals(&mut self, material_id: u8) -> Vec<f32> {
        match material_id as usize {
            i if i < 4 => std::mem::take(&mut self.model.base_parts[i].normals),
            _ => Vec::new(),
        }
    }
});

#[wasm_bindgen]
#[allow(clippy::too_many_arguments)]
pub fn build_inlay_preview(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    options_json: &str,
) -> Result<InlayPreviewResult, JsValue> {
    let (grid, route_local_m) =
        decode_inputs(cols, rows, width_m, depth_m, elevations_m, route_xy_m)
            .map_err(|err| JsValue::from_str(&err))?;
    let options = parse_inlay_options(options_json).map_err(|err| JsValue::from_str(&err))?;

    let model = build_inlay_model(&grid, &route_local_m, &options)
        .map_err(|err| JsValue::from_str(&err.to_string()))?;

    Ok(InlayPreviewResult { model })
}

#[wasm_bindgen]
#[allow(clippy::too_many_arguments)]
pub fn build_multicolor_inlay_preview(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    water_mask: &[u8],
    options_json: &str,
    colors_json: &str,
) -> Result<MultiColorInlayPreviewResult, JsValue> {
    let (grid, route_local_m) =
        decode_inputs(cols, rows, width_m, depth_m, elevations_m, route_xy_m)
            .map_err(|err| JsValue::from_str(&err))?;
    let inlay_options = parse_inlay_options(options_json).map_err(|err| JsValue::from_str(&err))?;
    let color_options = parse_color_options(colors_json).map_err(|err| JsValue::from_str(&err))?;
    let mask_opt = decode_water_mask(grid.cols, grid.rows, water_mask)
        .map_err(|err| JsValue::from_str(&err))?;

    let model = build_multicolor_inlay_model(
        &grid,
        &route_local_m,
        &inlay_options,
        &color_options,
        mask_opt,
    )
    .map_err(|err| JsValue::from_str(&err.to_string()))?;

    Ok(MultiColorInlayPreviewResult { model })
}

#[wasm_bindgen]
pub fn build_tolerance_test_stl(options_json: &str) -> Result<Vec<u8>, JsValue> {
    let options = parse_inlay_options(options_json).map_err(|err| JsValue::from_str(&err))?;
    generate_tolerance_test_stl(&options).map_err(|err| JsValue::from_str(&err.to_string()))
}

#[wasm_bindgen]
#[allow(clippy::too_many_arguments)]
pub fn export_inlay_part_stl(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    part: &str,
    options_json: &str,
) -> Result<Vec<u8>, JsValue> {
    export_part_stl_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        elevations_m,
        route_xy_m,
        part,
        options_json,
    )
    .map_err(|err| JsValue::from_str(&err))
}

#[wasm_bindgen]
#[allow(clippy::too_many_arguments)]
pub fn export_inlay_3mf(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    water_mask: &[u8],
    route_name: &str,
    options_json: &str,
    colors_json: &str,
    palette_json: &str,
) -> Result<Vec<u8>, JsValue> {
    export_3mf_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        elevations_m,
        route_xy_m,
        water_mask,
        route_name,
        options_json,
        colors_json,
        palette_json,
    )
    .map_err(|err| JsValue::from_str(&err))
}

#[wasm_bindgen]
#[allow(clippy::too_many_arguments)]
pub fn export_inlay_bundle_zip(
    cols: u32,
    rows: u32,
    width_m: f64,
    depth_m: f64,
    elevations_m: &[f32],
    route_xy_m: &[f32],
    water_mask: &[u8],
    route_name: &str,
    multicolor: bool,
    options_json: &str,
    colors_json: &str,
    palette_json: &str,
) -> Result<Vec<u8>, JsValue> {
    export_bundle_zip_bytes(
        cols,
        rows,
        width_m,
        depth_m,
        elevations_m,
        route_xy_m,
        water_mask,
        route_name,
        multicolor,
        options_json,
        colors_json,
        palette_json,
    )
    .map_err(|err| JsValue::from_str(&err))
}
