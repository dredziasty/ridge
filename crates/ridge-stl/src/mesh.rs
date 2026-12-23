use crate::StlError;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(u8)]
pub enum MaterialId {
    Terrain = 0,
    Rock = 1,
    Water = 2,
    Label = 3,
}

impl MaterialId {
    pub const ALL: [Self; 4] = [Self::Terrain, Self::Rock, Self::Water, Self::Label];

    pub fn index(self) -> usize {
        self as usize
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Terrain => "Ziemia",
            Self::Rock => "Skaly",
            Self::Water => "Woda",
            Self::Label => "Napis",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct ColorOptions {
    pub enable_rock: bool,
    /// Elevation threshold in meters ASL above which terrain is classified as rock.
    pub rock_min_elevation_m: f64,
    /// Slope threshold in degrees above which terrain is classified as rock.
    pub rock_min_slope_deg: f64,
    pub enable_water: bool,
    /// DEM fallback when no OSM water mask is supplied (0 = disabled).
    pub water_level_pct: f64,
    /// Thickness of the colored top shell in millimeters.
    pub color_depth_mm: f64,
}

impl Default for ColorOptions {
    fn default() -> Self {
        Self {
            enable_rock: true,
            rock_min_elevation_m: 1550.0,
            rock_min_slope_deg: 30.0,
            enable_water: true,
            water_level_pct: 0.0,
            color_depth_mm: 1.2,
        }
    }
}

impl ColorOptions {
    pub fn validate(&self) -> Result<(), StlError> {
        let check = |value: f64, min: f64, max: f64, name: &str| {
            if !value.is_finite() || value < min || value > max {
                return Err(StlError::InvalidInput(format!(
                    "{name} must be between {min} and {max}"
                )));
            }
            Ok(())
        };

        check(
            self.rock_min_elevation_m,
            0.0,
            9000.0,
            "rock_min_elevation_m",
        )?;
        check(self.rock_min_slope_deg, 5.0, 85.0, "rock_min_slope_deg")?;
        check(self.water_level_pct, 0.0, 40.0, "water_level_pct")?;
        check(self.color_depth_mm, 0.4, 10.0, "color_depth_mm")?;
        Ok(())
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct MaterialPalette {
    pub terrain: String,
    pub rock: String,
    pub water: String,
    pub label: String,
}

impl Default for MaterialPalette {
    fn default() -> Self {
        Self {
            terrain: "#5F7A54".into(),
            rock: "#8E949E".into(),
            water: "#3B82F6".into(),
            label: "#F8FAFC".into(),
        }
    }
}

impl MaterialPalette {
    pub fn color_for(&self, id: MaterialId) -> &str {
        match id {
            MaterialId::Terrain => &self.terrain,
            MaterialId::Rock => &self.rock,
            MaterialId::Water => &self.water,
            MaterialId::Label => &self.label,
        }
    }
}

#[derive(Debug, Clone, Default)]
pub struct MaterialMesh {
    /// Flat triangle vertex positions: `[x0, y0, z0, x1, y1, z1, x2, y2, z2, ...]`.
    pub positions: Vec<f32>,
    /// Flat per-vertex normals matching `positions`.
    pub normals: Vec<f32>,
    pub triangle_count: u32,
}

impl MaterialMesh {
    pub(crate) fn push_tri(&mut self, a: [f32; 3], b: [f32; 3], c: [f32; 3]) {
        let n = triangle_normal(a, b, c);
        self.positions.extend_from_slice(&a);
        self.positions.extend_from_slice(&b);
        self.positions.extend_from_slice(&c);
        self.normals.extend_from_slice(&n);
        self.normals.extend_from_slice(&n);
        self.normals.extend_from_slice(&n);
        self.triangle_count += 1;
    }

    /// Computes exact enclosed volume in cubic millimeters using signed tetrahedron sums.
    pub fn volume_mm3(&self) -> f64 {
        let mut sum = 0.0_f64;
        for tri in self.positions.chunks_exact(9) {
            let p0 = [f64::from(tri[0]), f64::from(tri[1]), f64::from(tri[2])];
            let p1 = [f64::from(tri[3]), f64::from(tri[4]), f64::from(tri[5])];
            let p2 = [f64::from(tri[6]), f64::from(tri[7]), f64::from(tri[8])];
            let cross = [
                p1[1] * p2[2] - p1[2] * p2[1],
                p1[2] * p2[0] - p1[0] * p2[2],
                p1[0] * p2[1] - p1[1] * p2[0],
            ];
            sum += p0[0] * cross[0] + p0[1] * cross[1] + p0[2] * cross[2];
        }
        (sum / 6.0).abs()
    }
    /// Drops per-vertex normals (not used by STL/3MF encoders) to reduce peak export memory.
    pub fn release_normals(&mut self) {
        self.normals = Vec::new();
    }
}

pub const INLAY_BASE_STL_HEADER: &str = "Ridge inlay map base (units: mm)";
pub const INLAY_INSERT_STL_HEADER: &str = "Ridge inlay route insert (units: mm)";

/// Serializes any `MaterialMesh` to a standard binary STL buffer.
pub fn mesh_to_binary_stl(mesh: &MaterialMesh, header_label: &str) -> Result<Vec<u8>, StlError> {
    let mut bytes = Vec::with_capacity(84 + mesh.triangle_count as usize * 50);
    let mut header = [0_u8; 80];
    let raw = header_label.as_bytes();
    let len = raw.len().min(80);
    header[..len].copy_from_slice(&raw[..len]);
    bytes.extend_from_slice(&header);
    bytes.extend_from_slice(&mesh.triangle_count.to_le_bytes());

    for tri in mesh.positions.chunks_exact(9) {
        let a = [tri[0], tri[1], tri[2]];
        let b = [tri[3], tri[4], tri[5]];
        let c = [tri[6], tri[7], tri[8]];
        let normal = triangle_normal(a, b, c);
        for v in [normal, a, b, c] {
            for coord in v {
                bytes.extend_from_slice(&coord.to_le_bytes());
            }
        }
        bytes.extend_from_slice(&0_u16.to_le_bytes());
    }

    Ok(bytes)
}

pub(crate) fn triangle_normal(a: [f32; 3], b: [f32; 3], c: [f32; 3]) -> [f32; 3] {
    let ab = [
        f64::from(b[0]) - f64::from(a[0]),
        f64::from(b[1]) - f64::from(a[1]),
        f64::from(b[2]) - f64::from(a[2]),
    ];
    let ac = [
        f64::from(c[0]) - f64::from(a[0]),
        f64::from(c[1]) - f64::from(a[1]),
        f64::from(c[2]) - f64::from(a[2]),
    ];
    let nx = ab[1] * ac[2] - ab[2] * ac[1];
    let ny = ab[2] * ac[0] - ab[0] * ac[2];
    let nz = ab[0] * ac[1] - ab[1] * ac[0];
    let len = (nx * nx + ny * ny + nz * nz).sqrt();
    if len == 0.0 {
        [0.0, 0.0, 0.0]
    } else {
        [(nx / len) as f32, (ny / len) as f32, (nz / len) as f32]
    }
}

/// Appends a watertight axis-aligned box `[x0..x1] × [y0..y1] × [z0..z1]`.
pub(crate) fn append_watertight_box(
    mesh: &mut MaterialMesh,
    x0: f32,
    x1: f32,
    y0: f32,
    y1: f32,
    z0: f32,
    z1: f32,
) {
    let p000 = [x0, y0, z0];
    let p100 = [x1, y0, z0];
    let p110 = [x1, y1, z0];
    let p010 = [x0, y1, z0];
    let p001 = [x0, y0, z1];
    let p101 = [x1, y0, z1];
    let p111 = [x1, y1, z1];
    let p011 = [x0, y1, z1];

    // Top (+Z)
    mesh.push_tri(p001, p101, p111);
    mesh.push_tri(p001, p111, p011);
    // Bottom (-Z)
    mesh.push_tri(p000, p110, p100);
    mesh.push_tri(p000, p010, p110);
    // South (-Y)
    mesh.push_tri(p001, p000, p100);
    mesh.push_tri(p001, p100, p101);
    // North (+Y)
    mesh.push_tri(p111, p110, p010);
    mesh.push_tri(p111, p010, p011);
    // West (-X)
    mesh.push_tri(p011, p010, p000);
    mesh.push_tri(p011, p000, p001);
    // East (+X)
    mesh.push_tri(p101, p100, p110);
    mesh.push_tri(p101, p110, p111);
}
