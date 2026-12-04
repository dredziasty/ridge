//! Pure-Rust analytical projection between WGS84 (EPSG:4326) and PUWG 1992 (EPSG:2180)
//! on the GRS80 ellipsoid, plus fast Poland bounding-box checks.

/// GRS80 ellipsoid semi-major axis (meters).
const GRS80_A: f64 = 6_378_137.0;
/// GRS80 inverse flattening.
const GRS80_INV_F: f64 = 298.257_222_101;
/// Central meridian for PUWG 1992 (19°E).
const PUWG92_LON0_DEG: f64 = 19.0;
/// Scale factor on the central meridian for PUWG 1992.
const PUWG92_K0: f64 = 0.9993;
/// False easting (meters).
const PUWG92_FALSE_EASTING: f64 = 500_000.0;
/// False northing (meters).
const PUWG92_FALSE_NORTHING: f64 = -5_300_000.0;

// Generous bounding box covering all of Poland including border peaks (Rysy, Śnieżka, Babia Góra).
pub const POLAND_MIN_LON: f64 = 14.07;
pub const POLAND_MAX_LON: f64 = 24.15;
pub const POLAND_MIN_LAT: f64 = 48.99;
pub const POLAND_MAX_LAT: f64 = 54.85;

/// Coordinates in Polish PUWG 1992 (EPSG:2180) planar system.
///
/// Named explicitly as `easting` / `northing` to avoid confusion between
/// Polish geodetic convention (`X` = northing, `Y` = easting) and GIS/WCS 1.0.0
/// BBOX convention (`min_easting, min_northing, max_easting, max_northing`).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Puwg92 {
    /// Horizontal easting (~170_000 .. 865_000 m across Poland; `Y` in geodetic EPSG:2180).
    pub easting: f64,
    /// Vertical northing (~130_000 .. 780_000 m across Poland; `X` in geodetic EPSG:2180).
    pub northing: f64,
}

pub fn is_point_in_poland(lon: f64, lat: f64) -> bool {
    (POLAND_MIN_LON..=POLAND_MAX_LON).contains(&lon)
        && (POLAND_MIN_LAT..=POLAND_MAX_LAT).contains(&lat)
}

pub fn bbox_intersects_poland(min_lon: f64, min_lat: f64, max_lon: f64, max_lat: f64) -> bool {
    max_lon >= POLAND_MIN_LON
        && min_lon <= POLAND_MAX_LON
        && max_lat >= POLAND_MIN_LAT
        && min_lat <= POLAND_MAX_LAT
}

fn meridian_arc(lat_rad: f64, e2: f64) -> f64 {
    let e4 = e2 * e2;
    let e6 = e4 * e2;
    let c0 = 1.0 - e2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0;
    let c2 = 3.0 * e2 / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0;
    let c4 = 15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0;
    let c6 = 35.0 * e6 / 3072.0;

    GRS80_A
        * (c0 * lat_rad
            - c2 * (2.0 * lat_rad).sin()
            + c4 * (4.0 * lat_rad).sin()
            - c6 * (6.0 * lat_rad).sin())
}

/// Converts WGS84 / ETRS89 geographic coordinates (`lon_deg`, `lat_deg`) to PUWG 1992 (EPSG:2180).
pub fn wgs84_to_puwg92(lon_deg: f64, lat_deg: f64) -> Puwg92 {
    let f = 1.0 / GRS80_INV_F;
    let e2 = 2.0 * f - f * f;
    let ep2 = e2 / (1.0 - e2);

    let lat = lat_deg.to_radians();
    let lon = lon_deg.to_radians();
    let lon0 = PUWG92_LON0_DEG.to_radians();

    let sin_lat = lat.sin();
    let cos_lat = lat.cos();
    let tan_lat = lat.tan();

    let n = GRS80_A / (1.0 - e2 * sin_lat * sin_lat).sqrt();
    let t = tan_lat * tan_lat;
    let c = ep2 * cos_lat * cos_lat;
    let a = (lon - lon0) * cos_lat;
    let a2 = a * a;
    let a3 = a2 * a;
    let a4 = a2 * a2;
    let a5 = a4 * a;
    let a6 = a4 * a2;

    let m = meridian_arc(lat, e2);

    let easting = PUWG92_FALSE_EASTING
        + PUWG92_K0
            * n
            * (a + (1.0 - t + c) * a3 / 6.0
                + (5.0 - 18.0 * t + t * t + 72.0 * c - 58.0 * ep2) * a5 / 120.0);

    let northing = PUWG92_FALSE_NORTHING
        + PUWG92_K0
            * (m + n
                * tan_lat
                * (a2 / 2.0
                    + (5.0 - t + 9.0 * c + 4.0 * c * c) * a4 / 24.0
                    + (61.0 - 58.0 * t + t * t + 600.0 * c - 330.0 * ep2) * a6 / 720.0));

    Puwg92 { easting, northing }
}

/// Converts PUWG 1992 (EPSG:2180) planar coordinates back to WGS84 (`lon_deg`, `lat_deg`).
#[cfg(test)]
pub fn puwg92_to_wgs84(pt: Puwg92) -> (f64, f64) {
    let f = 1.0 / GRS80_INV_F;
    let e2 = 2.0 * f - f * f;
    let ep2 = e2 / (1.0 - e2);
    let e1 = (1.0 - (1.0 - e2).sqrt()) / (1.0 + (1.0 - e2).sqrt());

    let x = pt.easting - PUWG92_FALSE_EASTING;
    let y = pt.northing - PUWG92_FALSE_NORTHING;
    let m = y / PUWG92_K0;

    let e4 = e2 * e2;
    let e6 = e4 * e2;
    let mu = m / (GRS80_A * (1.0 - e2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0));

    let e1_2 = e1 * e1;
    let e1_3 = e1_2 * e1;
    let e1_4 = e1_2 * e1_2;

    let phi1 = mu
        + (3.0 * e1 / 2.0 - 27.0 * e1_3 / 32.0) * (2.0 * mu).sin()
        + (21.0 * e1_2 / 16.0 - 55.0 * e1_4 / 32.0) * (4.0 * mu).sin()
        + (151.0 * e1_3 / 96.0) * (6.0 * mu).sin()
        + (1097.0 * e1_4 / 512.0) * (8.0 * mu).sin();

    let sin_p = phi1.sin();
    let cos_p = phi1.cos();
    let tan_p = phi1.tan();

    let c1 = ep2 * cos_p * cos_p;
    let t1 = tan_p * tan_p;
    let denom = 1.0 - e2 * sin_p * sin_p;
    let n1 = GRS80_A / denom.sqrt();
    let r1 = GRS80_A * (1.0 - e2) / denom.powf(1.5);
    let d = x / (n1 * PUWG92_K0);
    let d2 = d * d;
    let d3 = d2 * d;
    let d4 = d2 * d2;
    let d5 = d4 * d;
    let d6 = d4 * d2;

    let lat = phi1
        - (n1 * tan_p / r1)
            * (d2 / 2.0
                - (5.0 + 3.0 * t1 + 10.0 * c1 - 4.0 * c1 * c1 - 9.0 * ep2) * d4 / 24.0
                + (61.0 + 90.0 * t1 + 298.0 * c1 + 45.0 * t1 * t1 - 252.0 * ep2 - 3.0 * c1 * c1)
                    * d6
                    / 720.0);

    let lon = PUWG92_LON0_DEG.to_radians()
        + (d - (1.0 + 2.0 * t1 + c1) * d3 / 6.0
            + (5.0 - 2.0 * c1 + 28.0 * t1 - 3.0 * c1 * c1 + 8.0 * ep2 + 24.0 * t1 * t1)
                * d5
                / 120.0)
            / cos_p;

    (lon.to_degrees(), lat.to_degrees())
}

#[cfg(test)]
#[path = "crs2180_tests.rs"]
mod tests;
