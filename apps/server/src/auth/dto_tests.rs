use super::{super::model::MapLayersSettings, *};

#[test]
fn parses_empty_json_into_defaults() {
    let parsed = UserMapSettingsDto::from_json_value(serde_json::json!({}));
    assert_eq!(parsed, UserMapSettingsDto::default());
    assert!(parsed.is_3d);
    assert_eq!(parsed.exaggeration, 1.3);
    assert!(parsed.layers.trails_vector);
    assert!(!parsed.layers.trails_hiking);
    assert!(parsed.layers.hillshade);
    assert!(parsed.layers.route);
    assert!(!parsed.layers.show_all_routes);
}

#[test]
fn sanitizes_exaggeration_and_basemap() {
    let raw = UserMapSettingsDto {
        basemap: Some("  ".into()),
        is_3d: false,
        exaggeration: 9.76,
        layers: MapLayersSettings::default(),
    }
    .sanitized();
    assert_eq!(raw.basemap, None);
    assert_eq!(raw.exaggeration, 3.0);

    let nan_case = UserMapSettingsDto {
        basemap: Some(format!("  {}  ", "a".repeat(100))),
        is_3d: true,
        exaggeration: f64::NAN,
        layers: MapLayersSettings::default(),
    }
    .sanitized();
    assert_eq!(nan_case.basemap.as_deref().map(str::len), Some(64));
    assert_eq!(nan_case.exaggeration, 1.3);
}

#[test]
fn login_params_deserializes_iss_next_and_ignores_extra_oidc_fields() {
    let full: LoginParams = serde_json::from_value(serde_json::json!({
        "iss": "https://id.example.com",
        "next": "/studio/abc",
        "login_hint": "alice",
        "target_link_uri": "https://ridge.example.com/"
    }))
    .unwrap();
    assert_eq!(full.iss.as_deref(), Some("https://id.example.com"));
    assert_eq!(full.next.as_deref(), Some("/studio/abc"));

    let empty: LoginParams = serde_json::from_value(serde_json::json!({})).unwrap();
    assert_eq!(empty.iss, None);
    assert_eq!(empty.next, None);
}
