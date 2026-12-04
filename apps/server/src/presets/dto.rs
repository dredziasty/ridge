use super::error::PresetError;
use ridge_stl::InlayOptions;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(transparent)]
pub struct StudioConfigDto(pub Map<String, Value>);

impl StudioConfigDto {
    pub fn into_value(self) -> Value {
        Value::Object(self.0)
    }

    pub fn from_value(value: Value) -> Self {
        match value {
            Value::Object(map) => Self(map),
            _ => Self(Map::new()),
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct StudioPresetDto {
    pub id: String,
    pub name: String,
    pub description: String,
    pub is_default: bool,
    pub is_system: bool,
    pub can_edit: bool,
    pub config: StudioConfigDto,
    pub created_at: String,
    pub updated_at: String,
}

#[derive(Debug, Deserialize)]
pub struct CreatePresetPayload {
    pub name: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub is_default: bool,
    #[serde(default)]
    pub is_system: bool,
    pub config: StudioConfigDto,
}

#[derive(Debug, Deserialize)]
pub struct UpdatePresetPayload {
    pub name: Option<String>,
    pub description: Option<String>,
    pub is_default: Option<bool>,
    pub config: Option<StudioConfigDto>,
}

#[derive(Debug, Clone, Deserialize, Default)]
#[serde(transparent)]
pub struct ToleranceTestOptionsDto(InlayOptions);

impl TryFrom<ToleranceTestOptionsDto> for InlayOptions {
    type Error = PresetError;

    fn try_from(dto: ToleranceTestOptionsDto) -> Result<Self, Self::Error> {
        dto.0
            .validate()
            .map_err(|err| PresetError::InvalidInput(err.to_string()))?;
        Ok(dto.0)
    }
}
