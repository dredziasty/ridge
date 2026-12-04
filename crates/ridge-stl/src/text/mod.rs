mod extrude;
mod font;
mod font_symbols;
mod layout;

pub(crate) use extrude::{append_extruded_strokes_in_box, rasterize_strokes_sdf};
pub(crate) use layout::layout_label_strokes;

use crate::StlError;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LabelPlacement {
    #[default]
    FrontPlaque,
    BottomDeboss,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct LabelOptions {
    pub enabled: bool,
    pub title: String,
    pub subtitle: String,
    pub placement: LabelPlacement,
    pub font_size_mm: f64,
    pub depth_mm: f64,
}

impl Default for LabelOptions {
    fn default() -> Self {
        Self {
            enabled: false,
            title: String::new(),
            subtitle: String::new(),
            placement: LabelPlacement::FrontPlaque,
            font_size_mm: 5.5,
            depth_mm: 0.8,
        }
    }
}

impl LabelOptions {
    pub fn validate(&self) -> Result<(), StlError> {
        if !self.font_size_mm.is_finite() || !(3.0..=14.0).contains(&self.font_size_mm) {
            return Err(StlError::InvalidInput(
                "label.font_size_mm must be between 3.0 and 14.0".into(),
            ));
        }
        if !self.depth_mm.is_finite() || !(0.3..=2.0).contains(&self.depth_mm) {
            return Err(StlError::InvalidInput(
                "label.depth_mm must be between 0.3 and 2.0".into(),
            ));
        }
        Ok(())
    }

    pub fn has_text(&self) -> bool {
        self.enabled && (!self.title.trim().is_empty() || !self.subtitle.trim().is_empty())
    }
}

/// A 2D line segment in millimeters with half-stroke radius.
#[derive(Debug, Clone, Copy)]
pub(crate) struct StrokeSegment {
    pub a: [f64; 2],
    pub b: [f64; 2],
    pub radius: f64,
}
