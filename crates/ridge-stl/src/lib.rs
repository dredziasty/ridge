pub mod inlay;
mod marching_squares;
mod mesh;
#[cfg(test)]
mod tests;
pub mod text;
#[cfg(feature = "threemf")]
mod threemf;

#[cfg(feature = "threemf")]
pub use inlay::export_inlay_base_3mf;
pub use inlay::{
    BaseShape, DfmMetrics, InlayModel, InlayOptions, MountType, MultiColorInlayModel,
    PeakMarkerGeo, PeakMarkerStyle, PeakMarkersOptions, build_inlay_model,
    build_multicolor_inlay_model, build_tolerance_test_mesh, generate_tolerance_test_stl,
};
pub use mesh::{ColorOptions, MaterialId, MaterialMesh, MaterialPalette, mesh_to_binary_stl};
pub use text::{LabelOptions, LabelPlacement};

use std::fmt;

#[derive(Debug, Clone)]
pub enum StlError {
    InvalidInput(String),
    Export(String),
}

impl fmt::Display for StlError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidInput(msg) => write!(f, "{msg}"),
            Self::Export(msg) => write!(f, "Export error: {msg}"),
        }
    }
}

impl std::error::Error for StlError {}

/// Regular elevation grid in local metric coordinates.
/// Row `0` is the south edge (`y = 0`), row `rows - 1` is the north edge (`y = depth_m`).
/// Column `0` is the west edge (`x = 0`), column `cols - 1` is the east edge (`x = width_m`).
pub struct HeightGrid {
    pub cols: usize,
    pub rows: usize,
    pub width_m: f64,
    pub depth_m: f64,
    pub elevations_m: Vec<f64>,
}
