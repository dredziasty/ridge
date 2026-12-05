use super::{extract_exif, parse_exif_datetime, parse_offset};
use chrono::{Datelike, Timelike};

#[test]
fn parses_exif_datetime_with_explicit_offset() {
    let dt = parse_exif_datetime("2026:07:14 14:30:15", Some("+02:00"), None)
        .expect("should parse EXIF datetime");
    assert_eq!(dt.year(), 2026);
    assert_eq!(dt.month(), 7);
    assert_eq!(dt.day(), 14);
    assert_eq!(dt.hour(), 12);
    assert_eq!(dt.minute(), 30);
    assert_eq!(dt.second(), 15);
}

#[test]
fn parses_exif_datetime_with_fallback_timezone() {
    let dt = parse_exif_datetime("2026:07:14 14:30:15", None, Some(120))
        .expect("should parse EXIF datetime with fallback tz");
    assert_eq!(dt.hour(), 12);
    assert_eq!(dt.minute(), 30);
}

#[test]
fn rejects_zero_exif_datetime() {
    assert!(parse_exif_datetime("0000:00:00 00:00:00", None, None).is_none());
    assert!(parse_exif_datetime("", None, None).is_none());
}

#[test]
fn parses_timezone_offsets() {
    assert_eq!(parse_offset("+02:00").map(|o| o.local_minus_utc()), Some(7200));
    assert_eq!(parse_offset("-05:30").map(|o| o.local_minus_utc()), Some(-19800));
    assert_eq!(parse_offset("Z").map(|o| o.local_minus_utc()), Some(0));
    assert_eq!(parse_offset("+0200").map(|o| o.local_minus_utc()), Some(7200));
    assert!(parse_offset("+99:00").is_none());
}

#[test]
fn non_exif_bytes_return_default_metadata() {
    let meta = extract_exif(b"not an image", None);
    assert!(meta.lon.is_none());
    assert!(meta.lat.is_none());
    assert!(meta.taken_at.is_none());
    assert_eq!(meta.orientation, 1);
}
