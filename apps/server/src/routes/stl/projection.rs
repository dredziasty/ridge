use crate::routes::error::RouteError;

const METERS_PER_DEG_LAT: f64 = 111_319.490_793_273_58;
const MIN_SPAN_M: f64 = 200.0;
const MIN_MARGIN_M: f64 = 250.0;

#[derive(Clone, Copy, Debug)]
pub(super) struct DemCropParams {
    pub margin_pct: f64,
    pub rotation_deg: f64,
    pub offset_x_pct: f64,
    pub offset_y_pct: f64,
    pub square_crop: bool,
}

#[derive(Clone, Copy)]
pub(super) struct LocalProjection {
    pub center_lon: f64,
    pub center_lat: f64,
    pub meters_per_deg_lon: f64,
    pub cos_rot: f64,
    pub sin_rot: f64,
    pub origin_x: f64,
    pub origin_y: f64,
    pub width_m: f64,
    pub depth_m: f64,
}

impl LocalProjection {
    pub fn project(&self, lon: f64, lat: f64) -> [f64; 2] {
        let gx = (lon - self.center_lon) * self.meters_per_deg_lon;
        let gy = (lat - self.center_lat) * METERS_PER_DEG_LAT;
        let rx = gx * self.cos_rot + gy * self.sin_rot;
        let ry = -gx * self.sin_rot + gy * self.cos_rot;
        [rx - self.origin_x, ry - self.origin_y]
    }

    pub fn unproject(&self, x_local: f64, y_local: f64) -> (f64, f64) {
        let rx = self.origin_x + x_local;
        let ry = self.origin_y + y_local;
        let gx = rx * self.cos_rot - ry * self.sin_rot;
        let gy = rx * self.sin_rot + ry * self.cos_rot;
        (
            self.center_lon + gx / self.meters_per_deg_lon,
            self.center_lat + gy / METERS_PER_DEG_LAT,
        )
    }

    pub fn corners_lon_lat(&self) -> [(f64, f64); 4] {
        [
            self.unproject(0.0, 0.0),
            self.unproject(self.width_m, 0.0),
            self.unproject(self.width_m, self.depth_m),
            self.unproject(0.0, self.depth_m),
        ]
    }

    pub fn lon_lat_bounds(&self) -> (f64, f64, f64, f64) {
        let mut min_lon = f64::INFINITY;
        let mut max_lon = f64::NEG_INFINITY;
        let mut min_lat = f64::INFINITY;
        let mut max_lat = f64::NEG_INFINITY;
        for (lon, lat) in self.corners_lon_lat() {
            min_lon = min_lon.min(lon);
            max_lon = max_lon.max(lon);
            min_lat = min_lat.min(lat);
            max_lat = max_lat.max(lat);
        }
        (
            min_lon.clamp(-180.0, 180.0),
            min_lat.clamp(-85.0, 85.0),
            max_lon.clamp(-180.0, 180.0),
            max_lat.clamp(-85.0, 85.0),
        )
    }
}

pub(super) fn build_local_projection(
    coords: &[[f32; 2]],
    crop: DemCropParams,
) -> Result<(LocalProjection, Vec<[f64; 2]>), RouteError> {
    let mut min_lon = f64::INFINITY;
    let mut max_lon = f64::NEG_INFINITY;
    let mut min_lat = f64::INFINITY;
    let mut max_lat = f64::NEG_INFINITY;

    for &[lon_f32, lat_f32] in coords {
        let lon = f64::from(lon_f32);
        let lat = f64::from(lat_f32);
        if !(-180.0..=180.0).contains(&lon) || !(-85.0..=85.0).contains(&lat) {
            return Err(RouteError::InvalidInput(
                "Route coordinates out of range".into(),
            ));
        }
        min_lon = min_lon.min(lon);
        max_lon = max_lon.max(lon);
        min_lat = min_lat.min(lat);
        max_lat = max_lat.max(lat);
    }

    let center_lon = 0.5 * (min_lon + max_lon);
    let center_lat = 0.5 * (min_lat + max_lat);
    let meters_per_deg_lon = METERS_PER_DEG_LAT * center_lat.to_radians().cos().max(1e-6);

    let theta = crop.rotation_deg.to_radians();
    let cos_rot = theta.cos();
    let sin_rot = theta.sin();

    let mut min_x = f64::INFINITY;
    let mut max_x = f64::NEG_INFINITY;
    let mut min_y = f64::INFINITY;
    let mut max_y = f64::NEG_INFINITY;

    let mut rotated = Vec::with_capacity(coords.len());
    for &[lon_f32, lat_f32] in coords {
        let gx = (f64::from(lon_f32) - center_lon) * meters_per_deg_lon;
        let gy = (f64::from(lat_f32) - center_lat) * METERS_PER_DEG_LAT;
        let rx = gx * cos_rot + gy * sin_rot;
        let ry = -gx * sin_rot + gy * cos_rot;
        min_x = min_x.min(rx);
        max_x = max_x.max(rx);
        min_y = min_y.min(ry);
        max_y = max_y.max(ry);
        rotated.push([rx, ry]);
    }

    let raw_span_x = (max_x - min_x).max(MIN_SPAN_M);
    let raw_span_y = (max_y - min_y).max(MIN_SPAN_M);
    let (span_x, span_y) = if crop.square_crop {
        // For circle/hexagon cutouts, add diagonal headroom so the route fits cleanly inside
        let sq = raw_span_x.max(raw_span_y);
        (sq, sq)
    } else {
        (raw_span_x, raw_span_y)
    };
    let margin_m = (span_x.max(span_y) * (crop.margin_pct / 100.0)).max(MIN_MARGIN_M);

    let width_m = span_x + 2.0 * margin_m;
    let depth_m = span_y + 2.0 * margin_m;
    let shift_x = (crop.offset_x_pct / 100.0) * width_m;
    let shift_y = (crop.offset_y_pct / 100.0) * depth_m;

    let origin_x = 0.5 * (min_x + max_x) - 0.5 * span_x - margin_m + shift_x;
    let origin_y = 0.5 * (min_y + max_y) - 0.5 * span_y - margin_m + shift_y;

    let route_local_m = rotated
        .into_iter()
        .map(|[rx, ry]| [rx - origin_x, ry - origin_y])
        .collect();

    Ok((
        LocalProjection {
            center_lon,
            center_lat,
            meters_per_deg_lon,
            cos_rot,
            sin_rot,
            origin_x,
            origin_y,
            width_m,
            depth_m,
        },
        route_local_m,
    ))
}
