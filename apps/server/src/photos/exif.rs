use chrono::{DateTime, FixedOffset, NaiveDateTime, Utc};
use exif::{Exif, Field, In, Reader, Tag, Value};
use std::io::Cursor;

#[derive(Debug, Clone, Default, PartialEq)]
pub struct ExifMetadata {
    pub lon: Option<f64>,
    pub lat: Option<f64>,
    pub taken_at: Option<DateTime<Utc>>,
    pub orientation: u32,
}

pub fn extract_exif(raw: &[u8], fallback_tz_offset_minutes: Option<i32>) -> ExifMetadata {
    let mut cursor = Cursor::new(raw);
    let Ok(exif) = Reader::new().read_from_container(&mut cursor) else {
        return ExifMetadata {
            orientation: 1,
            ..Default::default()
        };
    };

    let (lat, lon) = extract_gps(&exif);
    let taken_at = extract_taken_at(&exif, fallback_tz_offset_minutes);
    let orientation = exif
        .get_field(Tag::Orientation, In::PRIMARY)
        .and_then(|f| f.value.get_uint(0))
        .filter(|&o| (1..=8).contains(&o))
        .unwrap_or(1);

    ExifMetadata {
        lon,
        lat,
        taken_at,
        orientation,
    }
}

fn extract_gps(exif: &Exif) -> (Option<f64>, Option<f64>) {
    let lat = exif
        .get_field(Tag::GPSLatitude, In::PRIMARY)
        .and_then(parse_dms_degrees);
    let lon = exif
        .get_field(Tag::GPSLongitude, In::PRIMARY)
        .and_then(parse_dms_degrees);

    let (Some(mut lat), Some(mut lon)) = (lat, lon) else {
        return (None, None);
    };

    if let Some(lat_ref) = field_ascii(exif, Tag::GPSLatitudeRef)
        && lat_ref.eq_ignore_ascii_case("S")
    {
        lat = -lat.abs();
    }
    if let Some(lon_ref) = field_ascii(exif, Tag::GPSLongitudeRef)
        && lon_ref.eq_ignore_ascii_case("W")
    {
        lon = -lon.abs();
    }

    if !lat.is_finite()
        || !lon.is_finite()
        || !(-90.0..=90.0).contains(&lat)
        || !(-180.0..=180.0).contains(&lon)
        || (lat.abs() < 1e-6 && lon.abs() < 1e-6)
    {
        return (None, None);
    }

    (Some(lat), Some(lon))
}

fn parse_dms_degrees(field: &Field) -> Option<f64> {
    let Value::Rational(vals) = &field.value else {
        return None;
    };
    if vals.len() < 3 {
        return None;
    }
    let deg = rational_to_f64(vals[0])?;
    let min = rational_to_f64(vals[1])?;
    let sec = rational_to_f64(vals[2])?;
    let total = deg + (min / 60.0) + (sec / 3600.0);
    total.is_finite().then_some(total)
}

fn rational_to_f64(r: exif::Rational) -> Option<f64> {
    if r.denom == 0 {
        return None;
    }
    let val = f64::from(r.num) / f64::from(r.denom);
    val.is_finite().then_some(val)
}

fn field_ascii(exif: &Exif, tag: Tag) -> Option<String> {
    let field = exif.get_field(tag, In::PRIMARY)?;
    if let Value::Ascii(ref vec) = field.value {
        for bytes in vec {
            if let Ok(s) = std::str::from_utf8(bytes) {
                let trimmed = s.trim_matches(char::from(0)).trim();
                if !trimmed.is_empty() {
                    return Some(trimmed.to_string());
                }
            }
        }
    }
    None
}

fn extract_taken_at(exif: &Exif, fallback_tz_offset_minutes: Option<i32>) -> Option<DateTime<Utc>> {
    let pairs = [
        (Tag::DateTimeOriginal, Tag::OffsetTimeOriginal),
        (Tag::DateTimeDigitized, Tag::OffsetTimeDigitized),
        (Tag::DateTime, Tag::OffsetTime),
    ];

    for (dt_tag, offset_tag) in pairs {
        let Some(raw_dt) = field_ascii(exif, dt_tag) else {
            continue;
        };
        let raw_offset = field_ascii(exif, offset_tag);
        if let Some(parsed) =
            parse_exif_datetime(&raw_dt, raw_offset.as_deref(), fallback_tz_offset_minutes)
        {
            return Some(parsed);
        }
    }
    None
}

pub(crate) fn parse_exif_datetime(
    raw_dt: &str,
    raw_offset: Option<&str>,
    fallback_tz_offset_minutes: Option<i32>,
) -> Option<DateTime<Utc>> {
    let trimmed = raw_dt.trim();
    if trimmed.is_empty() || trimmed.starts_with("0000:00:00") {
        return None;
    }

    let naive = NaiveDateTime::parse_from_str(trimmed, "%Y:%m:%d %H:%M:%S")
        .or_else(|_| NaiveDateTime::parse_from_str(trimmed, "%Y-%m-%d %H:%M:%S"))
        .ok()?;

    if let Some(offset) = raw_offset.and_then(parse_offset) {
        return naive.and_local_timezone(offset).single().map(|dt| dt.to_utc());
    }

    if let Some(mins) = fallback_tz_offset_minutes
        && (-840..=840).contains(&mins)
        && let Some(offset) = FixedOffset::east_opt(mins * 60)
    {
        return naive.and_local_timezone(offset).single().map(|dt| dt.to_utc());
    }

    Some(DateTime::from_naive_utc_and_offset(naive, Utc))
}

pub(crate) fn parse_offset(raw: &str) -> Option<FixedOffset> {
    let s = raw.trim();
    if s.eq_ignore_ascii_case("Z") {
        return FixedOffset::east_opt(0);
    }
    let (sign, rest) = match s.as_bytes().first()? {
        b'+' => (1, &s[1..]),
        b'-' => (-1, &s[1..]),
        _ => return None,
    };
    let (hours_str, mins_str) = if let Some((h, m)) = rest.split_once(':') {
        (h, m)
    } else if rest.len() == 4 {
        (&rest[..2], &rest[2..])
    } else {
        return None;
    };
    let hours: i32 = hours_str.parse().ok()?;
    let mins: i32 = mins_str.parse().ok()?;
    if hours > 14 || mins >= 60 {
        return None;
    }
    FixedOffset::east_opt(sign * (hours * 3600 + mins * 60))
}

#[cfg(test)]
#[path = "exif_tests.rs"]
mod tests;
