use super::*;

#[test]
fn central_meridian_easting_is_exact_false_easting() {
    let p = wgs84_to_puwg92(19.0, 52.0);
    assert!((p.easting - 500_000.0).abs() < 1e-9);
    assert!(p.northing > 450_000.0 && p.northing < 470_000.0);
}

#[test]
fn reference_polish_geodetic_points_match_epsg2180() {
    let warsaw = wgs84_to_puwg92(21.0122287, 52.2296756);
    assert!(
        (warsaw.easting - 637_384.24).abs() < 0.05,
        "warsaw E = {}",
        warsaw.easting
    );
    assert!(
        (warsaw.northing - 486_754.55).abs() < 0.05,
        "warsaw N = {}",
        warsaw.northing
    );

    let swinica = wgs84_to_puwg92(20.009444, 49.219444);
    assert!(
        (swinica.easting - 573_485.76).abs() < 0.05,
        "swinica E = {}",
        swinica.easting
    );
    assert!(
        (swinica.northing - 150_704.79).abs() < 0.05,
        "swinica N = {}",
        swinica.northing
    );

    let rysy = wgs84_to_puwg92(20.088056, 49.179444);
    assert!(
        (rysy.easting - 579_272.39).abs() < 0.05,
        "rysy E = {}",
        rysy.easting
    );
    assert!(
        (rysy.northing - 146_338.80).abs() < 0.05,
        "rysy N = {}",
        rysy.northing
    );
}

#[test]
fn roundtrip_wgs84_puwg92_is_sub_millimeter() {
    let test_points = [
        (20.009444, 49.219444),
        (20.088056, 49.179444),
        (15.739722, 50.736111),
        (18.646638, 54.352025),
        (22.726111, 49.074722),
    ];

    for (lon, lat) in test_points {
        let p = wgs84_to_puwg92(lon, lat);
        let (lon2, lat2) = puwg92_to_wgs84(p);
        assert!((lon - lon2).abs() < 1e-7, "lon mismatch: {lon} vs {lon2}");
        assert!((lat - lat2).abs() < 1e-7, "lat mismatch: {lat} vs {lat2}");
    }
}

#[test]
fn poland_bbox_checks() {
    assert!(is_point_in_poland(20.0094, 49.2194));
    assert!(is_point_in_poland(20.0881, 49.1795));
    assert!(is_point_in_poland(15.7397, 50.7361));
    assert!(!is_point_in_poland(10.0, 46.5));
    assert!(!is_point_in_poland(20.1, 48.5));

    assert!(bbox_intersects_poland(19.9, 49.1, 20.2, 49.3));
    assert!(!bbox_intersects_poland(6.0, 45.0, 8.0, 47.0));
}
