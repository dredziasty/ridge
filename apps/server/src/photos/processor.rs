use super::{config::PhotoConfig, error::PhotoError};
use bytes::Bytes;
use image::{DynamicImage, ImageFormat, ImageReader, imageops::FilterType};
use std::io::Cursor;
use std::sync::Arc;
use tokio::sync::Semaphore;

const MAX_DECODED_PIXELS: u64 = 100_000_000;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum OriginalFormat {
    Jpeg,
    Png,
    Webp,
}

impl OriginalFormat {
    pub fn ext(self) -> &'static str {
        match self {
            Self::Jpeg => "jpg",
            Self::Png => "png",
            Self::Webp => "webp",
        }
    }

    pub fn mime(self) -> &'static str {
        match self {
            Self::Jpeg => "image/jpeg",
            Self::Png => "image/png",
            Self::Webp => "image/webp",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct InspectedImage {
    pub format: OriginalFormat,
    pub width: u32,
    pub height: u32,
}

#[derive(Debug, Clone)]
pub struct ProcessedPhoto {
    pub full_webp: Bytes,
    pub thumb_webp: Bytes,
    pub width: u32,
    pub height: u32,
}

#[derive(Clone)]
pub struct PhotoProcessor {
    config: PhotoConfig,
    semaphore: Arc<Semaphore>,
}

impl PhotoProcessor {
    pub fn new(config: PhotoConfig) -> Self {
        let permits = config.max_concurrent_process.max(1);
        Self {
            config,
            semaphore: Arc::new(Semaphore::new(permits)),
        }
    }

    pub fn config(&self) -> &PhotoConfig {
        &self.config
    }

    pub async fn process(
        &self,
        raw: Bytes,
        orientation: u32,
    ) -> Result<ProcessedPhoto, PhotoError> {
        let _permit = self
            .semaphore
            .acquire()
            .await
            .map_err(|_| PhotoError::Processing("Processor semaphore closed".into()))?;
        let cfg = self.config.clone();

        tokio::task::spawn_blocking(move || process_blocking(&raw, orientation, &cfg))
            .await
            .map_err(|err| PhotoError::Processing(format!("Image task join error: {err}")))?
    }
}

pub fn inspect_header(raw: &[u8]) -> Result<InspectedImage, PhotoError> {
    let reader = ImageReader::new(Cursor::new(raw))
        .with_guessed_format()
        .map_err(|err| PhotoError::UnsupportedFormat(format!("Cannot read image header: {err}")))?;

    let format = reader.format().ok_or_else(|| {
        PhotoError::UnsupportedFormat("Unsupported or unrecognized image format".into())
    })?;

    let original_format = match format {
        ImageFormat::Jpeg => OriginalFormat::Jpeg,
        ImageFormat::Png => OriginalFormat::Png,
        ImageFormat::WebP => OriginalFormat::Webp,
        other => {
            return Err(PhotoError::UnsupportedFormat(format!(
                "Unsupported image format: {other:?} (supported: JPEG, PNG, WebP)"
            )));
        }
    };

    let (width, height) = reader
        .into_dimensions()
        .map_err(|err| PhotoError::Processing(format!("Invalid image dimensions: {err}")))?;

    if width == 0 || height == 0 || u64::from(width) * u64::from(height) > MAX_DECODED_PIXELS {
        return Err(PhotoError::InvalidInput(
            "Image dimensions exceed allowed limit (max 100 MP)".into(),
        ));
    }

    Ok(InspectedImage {
        format: original_format,
        width,
        height,
    })
}

pub(crate) fn process_blocking(
    raw: &[u8],
    orientation: u32,
    cfg: &PhotoConfig,
) -> Result<ProcessedPhoto, PhotoError> {
    let inspected = inspect_header(raw)?;
    let image_format = match inspected.format {
        OriginalFormat::Jpeg => ImageFormat::Jpeg,
        OriginalFormat::Png => ImageFormat::Png,
        OriginalFormat::Webp => ImageFormat::WebP,
    };

    let decoded = ImageReader::with_format(Cursor::new(raw), image_format)
        .decode()
        .map_err(|err| PhotoError::Processing(format!("Failed to decode image: {err}")))?;

    let oriented = apply_exif_orientation(decoded, orientation);
    let full_img = resize_fit(&oriented, cfg.max_dim);
    let thumb_img = resize_fit(&full_img, cfg.thumb_dim);

    let width = full_img.width();
    let height = full_img.height();

    let full_webp = encode_lossy_webp(&full_img, cfg.webp_quality)?;
    let thumb_webp = encode_lossy_webp(&thumb_img, cfg.thumb_quality)?;

    Ok(ProcessedPhoto {
        full_webp,
        thumb_webp,
        width,
        height,
    })
}

fn apply_exif_orientation(img: DynamicImage, orientation: u32) -> DynamicImage {
    match orientation {
        2 => img.fliph(),
        3 => img.rotate180(),
        4 => img.flipv(),
        5 => img.rotate90().fliph(),
        6 => img.rotate90(),
        7 => img.rotate270().fliph(),
        8 => img.rotate270(),
        _ => img,
    }
}

fn resize_fit(img: &DynamicImage, max_dim: u32) -> DynamicImage {
    if img.width() <= max_dim && img.height() <= max_dim {
        return img.clone();
    }
    img.resize(max_dim, max_dim, FilterType::CatmullRom)
}

fn encode_lossy_webp(img: &DynamicImage, quality: f32) -> Result<Bytes, PhotoError> {
    let has_alpha = img.color().has_alpha();
    let mem = if has_alpha {
        let rgba = img.to_rgba8();
        let encoder = webp::Encoder::from_rgba(rgba.as_raw(), rgba.width(), rgba.height());
        encoder.encode(quality)
    } else {
        let rgb = img.to_rgb8();
        let encoder = webp::Encoder::from_rgb(rgb.as_raw(), rgb.width(), rgb.height());
        encoder.encode(quality)
    };

    if mem.is_empty() {
        return Err(PhotoError::Processing("WebP encoder produced empty output".into()));
    }

    Ok(Bytes::copy_from_slice(&mem))
}

#[cfg(test)]
#[path = "processor_tests.rs"]
mod tests;
