use super::{mount::MountType, shape::BaseShape};
use crate::{LabelOptions, StlError};
use serde::{Deserialize, Serialize};

pub(super) const MIN_WALL_ABOVE_MAGNET_MM: f64 = 1.0;
pub(super) const MIN_GROOVE_DEPTH_MM: f64 = 1.2;
pub(super) const MIN_SOLID_FLOOR_MM: f64 = 1.6;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PeakMarkerStyle {
    #[default]
    Cone,
    Cross,
    Pin,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct PeakMarkerGeo {
    pub id: String,
    pub name: String,
    pub lon: f64,
    pub lat: f64,
    #[serde(default)]
    pub elevation_m: Option<i32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct PeakMarkersOptions {
    pub enabled: bool,
    pub style: PeakMarkerStyle,
    /// Height of marker rising above local terrain/insert surface in millimeters.
    pub height_mm: f64,
    /// Outer diameter / width of marker in millimeters.
    pub size_mm: f64,
    /// Local DEM coordinates `[x_m, y_m]` in meters (used by WASM preview & projected by server).
    #[serde(default)]
    pub points_local_m: Vec<[f64; 2]>,
    /// Geographic coordinates of selected peaks (persisted in studio_config & projected on server export).
    #[serde(default)]
    pub points_geo: Vec<PeakMarkerGeo>,
}

impl Default for PeakMarkersOptions {
    fn default() -> Self {
        Self {
            enabled: false,
            style: PeakMarkerStyle::Cone,
            height_mm: 2.4,
            size_mm: 2.6,
            points_local_m: Vec::new(),
            points_geo: Vec::new(),
        }
    }
}

impl PeakMarkersOptions {
    pub fn validate(&self) -> Result<(), StlError> {
        if !self.height_mm.is_finite() || !(1.0..=6.0).contains(&self.height_mm) {
            return Err(StlError::InvalidInput(
                "peak_markers.height_mm must be between 1.0 and 6.0".into(),
            ));
        }
        if !self.size_mm.is_finite() || !(1.4..=6.0).contains(&self.size_mm) {
            return Err(StlError::InvalidInput(
                "peak_markers.size_mm must be between 1.4 and 6.0".into(),
            ));
        }
        if self.points_local_m.len() > 32 || self.points_geo.len() > 32 {
            return Err(StlError::InvalidInput(
                "At most 32 peak markers are supported".into(),
            ));
        }
        Ok(())
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct InlayOptions {
    pub size_mm: f64,
    pub base_mm: f64,
    pub z_scale: f64,
    pub margin_pct: f64,
    pub insert_width_mm: f64,
    pub clearance_mm: f64,
    pub protrude_mm: f64,
    pub magnet_enabled: bool,
    #[serde(default)]
    pub mount_type: Option<MountType>,
    pub magnet_diameter_mm: f64,
    pub magnet_depth_mm: f64,
    pub shape: BaseShape,
    pub corner_radius_mm: f64,
    pub keychain_hole_enabled: bool,
    pub keychain_hole_diameter_mm: f64,
    pub rotation_deg: f64,
    pub offset_x_pct: f64,
    pub offset_y_pct: f64,
    pub square_crop: bool,
    pub label: LabelOptions,
    #[serde(default)]
    pub peak_markers: PeakMarkersOptions,
    pub cell_size_mm: f64,
}

impl Default for InlayOptions {
    fn default() -> Self {
        Self {
            size_mm: 110.0,
            base_mm: 5.0,
            z_scale: 1.5,
            margin_pct: 15.0,
            insert_width_mm: 2.4,
            clearance_mm: 0.2,
            protrude_mm: 0.6,
            magnet_enabled: true,
            mount_type: Some(MountType::MagnetCenter),
            magnet_diameter_mm: 10.0,
            magnet_depth_mm: 2.2,
            shape: BaseShape::Rectangle,
            corner_radius_mm: 8.0,
            keychain_hole_enabled: false,
            keychain_hole_diameter_mm: 4.5,
            rotation_deg: 0.0,
            offset_x_pct: 0.0,
            offset_y_pct: 0.0,
            square_crop: false,
            label: LabelOptions::default(),
            peak_markers: PeakMarkersOptions::default(),
            cell_size_mm: 0.35,
        }
    }
}

impl InlayOptions {
    pub fn effective_mount_type(&self) -> MountType {
        self.mount_type.unwrap_or(if self.magnet_enabled {
            MountType::MagnetCenter
        } else {
            MountType::None
        })
    }

    pub fn effective_square_crop(&self) -> bool {
        self.square_crop || matches!(self.shape, BaseShape::Circle | BaseShape::Hexagon)
    }

    pub fn validate(&self) -> Result<(), StlError> {
        let check = |value: f64, min: f64, max: f64, name: &str| {
            if !value.is_finite() || value < min || value > max {
                return Err(StlError::InvalidInput(format!(
                    "{name} must be between {min} and {max}"
                )));
            }
            Ok(())
        };

        check(self.size_mm, 40.0, 350.0, "size_mm")?;
        check(self.base_mm, 2.5, 40.0, "base_mm")?;
        check(self.z_scale, 0.25, 10.0, "z_scale")?;
        check(self.margin_pct, 5.0, 100.0, "margin_pct")?;
        check(self.insert_width_mm, 1.0, 12.0, "insert_width_mm")?;
        check(self.clearance_mm, 0.0, 1.0, "clearance_mm")?;
        check(self.protrude_mm, 0.0, 4.0, "protrude_mm")?;
        check(self.magnet_diameter_mm, 4.0, 40.0, "magnet_diameter_mm")?;
        check(self.magnet_depth_mm, 0.8, 10.0, "magnet_depth_mm")?;
        check(self.corner_radius_mm, 1.0, 60.0, "corner_radius_mm")?;
        check(
            self.keychain_hole_diameter_mm,
            2.0,
            12.0,
            "keychain_hole_diameter_mm",
        )?;
        check(self.rotation_deg, -180.0, 180.0, "rotation_deg")?;
        check(self.offset_x_pct, -40.0, 40.0, "offset_x_pct")?;
        check(self.offset_y_pct, -40.0, 40.0, "offset_y_pct")?;
        check(self.cell_size_mm, 0.2, 5.0, "cell_size_mm")?;
        self.label.validate()?;
        self.peak_markers.validate()?;
        Ok(())
    }
}
