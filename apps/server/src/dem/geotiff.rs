use super::{error::DemError, is_valid_gugik_elevation};
use std::io::Cursor;
use tiff::decoder::{Decoder, DecodingResult};

/// Decodes a single-band GeoTIFF into `(width, height, Vec<f32>)` with nodata normalized to `f32::NAN`.
pub fn decode_geotiff_f32(bytes: &[u8]) -> Result<(usize, usize, Vec<f32>), DemError> {
    let mut decoder = Decoder::new(Cursor::new(bytes))
        .map_err(|e| DemError::Decode(format!("TIFF open error: {e}")))?;
    let (w, h) = decoder
        .dimensions()
        .map_err(|e| DemError::Decode(format!("TIFF dimensions error: {e}")))?;
    let width = w as usize;
    let height = h as usize;
    let expected = width
        .checked_mul(height)
        .ok_or_else(|| DemError::Decode("TIFF dimensions overflow".into()))?;
    if expected == 0 {
        return Err(DemError::Decode("Empty TIFF raster".into()));
    }

    let img = decoder
        .read_image()
        .map_err(|e| DemError::Decode(format!("TIFF decode error: {e}")))?;

    let mut out = Vec::with_capacity(expected);
    let push_norm = |out: &mut Vec<f32>, v: f64| {
        if is_valid_gugik_elevation(v) {
            out.push(v as f32);
        } else {
            out.push(f32::NAN);
        }
    };

    match img {
        DecodingResult::F32(vals) => {
            let stride = vals.len() / expected;
            if stride == 0 {
                return Err(DemError::Decode("Truncated f32 TIFF data".into()));
            }
            for chunk in vals.chunks_exact(stride).take(expected) {
                push_norm(&mut out, f64::from(chunk[0]));
            }
        }
        DecodingResult::F64(vals) => {
            let stride = vals.len() / expected;
            if stride == 0 {
                return Err(DemError::Decode("Truncated f64 TIFF data".into()));
            }
            for chunk in vals.chunks_exact(stride).take(expected) {
                push_norm(&mut out, chunk[0]);
            }
        }
        DecodingResult::I16(vals) => {
            let stride = vals.len() / expected;
            if stride == 0 {
                return Err(DemError::Decode("Truncated i16 TIFF data".into()));
            }
            for chunk in vals.chunks_exact(stride).take(expected) {
                push_norm(&mut out, f64::from(chunk[0]));
            }
        }
        DecodingResult::U16(vals) => {
            let stride = vals.len() / expected;
            if stride == 0 {
                return Err(DemError::Decode("Truncated u16 TIFF data".into()));
            }
            for chunk in vals.chunks_exact(stride).take(expected) {
                push_norm(&mut out, f64::from(chunk[0]));
            }
        }
        _ => return Err(DemError::Decode("Unsupported TIFF sample format".into())),
    }

    if out.len() != expected {
        return Err(DemError::Decode("Decoded TIFF pixel count mismatch".into()));
    }

    Ok((width, height, out))
}
