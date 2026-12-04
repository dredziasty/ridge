use super::{
    mapper::normalize_tags,
    thumbnail::{build_route_thumbnail_path, simplify_polyline_rdp},
};

#[test]
fn normalizes_and_deduplicates_tags_case_insensitively() {
    let input = vec![
        "  Tatry ".into(),
        "".into(),
        "tatry".into(),
        "KGP".into(),
        "Zima".into(),
    ];
    assert_eq!(normalize_tags(&input), vec!["Tatry", "KGP", "Zima"]);
}

#[test]
fn simplifies_dense_collinear_polyline_while_preserving_corners() {
    let mut pts = Vec::new();
    for i in 0..=50 {
        pts.push([19.90 + i as f32 * 0.0001, 49.25]);
    }
    for i in 1..=50 {
        pts.push([19.905, 49.25 + i as f32 * 0.0001]);
    }
    let simplified = simplify_polyline_rdp(&pts, 0.00018, 260);
    assert_eq!(simplified.len(), 3);
    assert_eq!(simplified[0], pts[0]);
    assert_eq!(simplified[1], pts[50]);
    assert_eq!(simplified[2], *pts.last().unwrap());
}

#[test]
fn builds_aspect_preserving_svg_thumbnail_path() {
    let pts = vec![[19.90_f32, 49.25], [19.95, 49.25], [20.00, 49.25]];
    let path = build_route_thumbnail_path(&pts).expect("should produce path");
    assert_eq!(path, "M5 22L39 22");
}

#[test]
fn thumbnail_path_handles_vertical_and_degenerate_routes() {
    let vertical = vec![[19.95_f32, 49.20], [19.95, 49.30]];
    let path = build_route_thumbnail_path(&vertical).expect("vertical path");
    assert_eq!(path, "M22 39L22 5");

    let degenerate = vec![[19.95_f32, 49.25], [19.95, 49.25]];
    let deg_path = build_route_thumbnail_path(&degenerate).expect("degenerate path");
    assert_eq!(deg_path, "M22 22L22 22");

    assert!(build_route_thumbnail_path(&[[19.95_f32, 49.25]]).is_none());
}
