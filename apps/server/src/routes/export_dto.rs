use super::error::RouteError;
use crate::dem::DemSourceMode;
use ridge_stl::{ColorOptions, InlayOptions, MaterialPalette};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DemSourceModeDto {
    Auto,
    Terrarium,
}

impl From<DemSourceModeDto> for DemSourceMode {
    fn from(dto: DemSourceModeDto) -> Self {
        match dto {
            DemSourceModeDto::Auto => Self::Auto,
            DemSourceModeDto::Terrarium => Self::Terrarium,
        }
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
pub struct DemSourceQuery {
    pub dem_source: Option<DemSourceModeDto>,
}

#[derive(Deserialize)]
pub struct DemQuery {
    #[serde(default = "default_margin_pct")]
    pub margin_pct: f64,
    #[serde(default)]
    pub rotation_deg: f64,
    #[serde(default)]
    pub offset_x_pct: f64,
    #[serde(default)]
    pub offset_y_pct: f64,
    #[serde(default)]
    pub square_crop: bool,
    #[serde(default = "default_max_grid")]
    pub max_grid: usize,
    #[serde(default)]
    pub dem_source: Option<DemSourceModeDto>,
}

#[derive(Debug, Clone, Deserialize, Default)]
#[serde(transparent)]
pub struct InlayOptionsDto(InlayOptions);

impl TryFrom<InlayOptionsDto> for InlayOptions {
    type Error = RouteError;

    fn try_from(dto: InlayOptionsDto) -> Result<Self, Self::Error> {
        dto.0
            .validate()
            .map_err(|err| RouteError::InvalidInput(err.to_string()))?;
        Ok(dto.0)
    }
}

#[derive(Debug, Clone, Deserialize, Default)]
#[serde(transparent)]
pub struct ColorOptionsDto(ColorOptions);

impl TryFrom<ColorOptionsDto> for ColorOptions {
    type Error = RouteError;

    fn try_from(dto: ColorOptionsDto) -> Result<Self, Self::Error> {
        dto.0
            .validate()
            .map_err(|err| RouteError::InvalidInput(err.to_string()))?;
        Ok(dto.0)
    }
}

#[derive(Debug, Clone, Deserialize, Default)]
#[serde(transparent)]
pub struct MaterialPaletteDto(MaterialPalette);

impl From<MaterialPaletteDto> for MaterialPalette {
    fn from(dto: MaterialPaletteDto) -> Self {
        dto.0
    }
}

#[derive(Deserialize, Default)]
#[serde(default)]
pub struct Export3mfPayload {
    pub options: InlayOptionsDto,
    pub colors: ColorOptionsDto,
    pub palette: MaterialPaletteDto,
}

#[derive(Deserialize, Default)]
#[serde(default)]
pub struct ExportBundlePayload {
    pub multicolor: bool,
    pub options: InlayOptionsDto,
    pub colors: ColorOptionsDto,
    pub palette: MaterialPaletteDto,
}

#[derive(Deserialize)]
pub struct RoutePlacesQuery {
    #[serde(default = "default_margin_pct")]
    pub margin_pct: f64,
    #[serde(default)]
    pub rotation_deg: f64,
    #[serde(default)]
    pub offset_x_pct: f64,
    #[serde(default)]
    pub offset_y_pct: f64,
    #[serde(default)]
    pub square_crop: bool,
    #[serde(default = "default_places_limit")]
    pub limit: usize,
}

#[derive(Debug, Clone, Serialize)]
pub struct RoutePlaceDto {
    pub id: String,
    pub name: String,
    pub kind: String,
    pub elevation_m: Option<i32>,
    pub lon: f64,
    pub lat: f64,
    pub x_m: f64,
    pub y_m: f64,
    pub distance_to_route_m: f64,
    pub on_route: bool,
    pub importance: i16,
}

#[derive(Debug, Clone, Serialize)]
pub struct RoutePlacesResponse {
    pub items: Vec<RoutePlaceDto>,
    pub indexed: bool,
}

fn default_places_limit() -> usize {
    15
}

fn default_margin_pct() -> f64 {
    15.0
}

fn default_max_grid() -> usize {
    220
}
