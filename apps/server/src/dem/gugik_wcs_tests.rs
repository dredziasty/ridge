use super::*;
use std::io::Cursor;
use tiff::encoder::{TiffEncoder, colortype::Gray32Float};

#[test]
fn decodes_f32_tiff_and_samples_bilinear_with_nodata() {
    let pixels = [2000.0_f32, 2100.0_f32, 2200.0_f32, 0.0_f32];
    let mut buf = Cursor::new(Vec::new());
    {
        let mut enc = TiffEncoder::new(&mut buf).unwrap();
        enc.write_image::<Gray32Float>(2, 2, &pixels).unwrap();
    }

    let (w, h, data) = decode_geotiff_f32(buf.get_ref()).expect("decode f32 tiff");
    assert_eq!((w, h), (2, 2));
    assert_eq!(data[0], 2000.0);
    assert_eq!(data[1], 2100.0);
    assert_eq!(data[2], 2200.0);
    assert!(data[3].is_nan(), "0.0 should normalize to NaN nodata");

    let raster = WcsRaster {
        min_e: 500_000.0,
        min_n: 150_000.0,
        max_e: 500_020.0,
        max_n: 150_020.0,
        width: w,
        height: h,
        data,
    };

    let tl = raster
        .sample_bilinear(Puwg92 {
            easting: 500_005.0,
            northing: 150_015.0,
        })
        .expect("top-left valid");
    assert!((tl - 2000.0).abs() < 1e-4);

    let top_mid = raster
        .sample_bilinear(Puwg92 {
            easting: 500_010.0,
            northing: 150_015.0,
        })
        .expect("top-mid valid");
    assert!((top_mid - 2050.0).abs() < 1e-4);

    let center = raster.sample_bilinear(Puwg92 {
        easting: 500_010.0,
        northing: 150_010.0,
    });
    assert!(center.is_none());
}
