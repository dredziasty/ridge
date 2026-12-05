use super::{OriginalFormat, inspect_header, process_blocking};
use crate::photos::config::PhotoConfig;
use image::{ImageFormat, Rgb, RgbImage};
use std::io::Cursor;

fn make_test_png(width: u32, height: u32) -> Vec<u8> {
    let mut img = RgbImage::new(width, height);
    for (x, y, px) in img.enumerate_pixels_mut() {
        *px = Rgb([(x % 256) as u8, (y % 256) as u8, ((x + y) % 256) as u8]);
    }
    let mut out = Cursor::new(Vec::new());
    img.write_to(&mut out, ImageFormat::Png)
        .expect("encode test png");
    out.into_inner()
}

#[test]
fn inspects_header_format_and_dimensions() {
    let raw = make_test_png(640, 480);
    let info = inspect_header(&raw).expect("inspect header");
    assert_eq!(info.format, OriginalFormat::Png);
    assert_eq!(info.width, 640);
    assert_eq!(info.height, 480);
}

#[test]
fn downscales_rotates_and_encodes_lossy_webp_with_thumb() {
    let raw = make_test_png(1200, 600);
    let cfg = PhotoConfig {
        max_dim: 800,
        thumb_dim: 200,
        webp_quality: 80.0,
        thumb_quality: 75.0,
        ..PhotoConfig::default()
    };

    // Orientation 6 rotates 90 deg CW -> portrait 600x1200 -> scaled to 400x800.
    let processed = process_blocking(&raw, 6, &cfg).expect("process png");
    assert_eq!(processed.width, 400);
    assert_eq!(processed.height, 800);
    assert!(processed.full_webp.starts_with(b"RIFF"));
    assert_eq!(&processed.full_webp[8..12], b"WEBP");
    assert!(processed.thumb_webp.starts_with(b"RIFF"));
    assert_eq!(&processed.thumb_webp[8..12], b"WEBP");
    assert!(processed.thumb_webp.len() < processed.full_webp.len());
}

#[test]
fn does_not_upscale_small_images() {
    let raw = make_test_png(320, 240);
    let cfg = PhotoConfig::default();

    let processed = process_blocking(&raw, 1, &cfg).expect("process small png");
    assert_eq!(processed.width, 320);
    assert_eq!(processed.height, 240);
}

#[test]
fn rejects_non_image_payload() {
    let cfg = PhotoConfig::default();
    assert!(inspect_header(b"plain text not an image").is_err());
    assert!(process_blocking(b"plain text not an image", 1, &cfg).is_err());
}
