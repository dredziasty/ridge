use super::{
    super::model::{
        DEFAULT_DISPLAY_ROUTE_COLOR, DEFAULT_PLANNING_ROUTE_COLOR, MapLayersSettings,
        MapSettingsPatch,
    },
    *,
};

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
    assert_eq!(parsed.planning_route_color, DEFAULT_PLANNING_ROUTE_COLOR);
    assert_eq!(parsed.display_route_color, DEFAULT_DISPLAY_ROUTE_COLOR);
}

#[test]
fn sanitizes_exaggeration_basemap_and_route_colors() {
    let raw = UserMapSettingsDto {
        basemap: Some("  ".into()),
        is_3d: false,
        exaggeration: 9.76,
        layers: MapLayersSettings::default(),
        planning_route_color: "  #0EA5E9  ".into(),
        display_route_color: "not-a-color".into(),
    }
    .sanitized();
    assert_eq!(raw.basemap, None);
    assert_eq!(raw.exaggeration, 3.0);
    assert_eq!(raw.planning_route_color, "#0ea5e9");
    assert_eq!(raw.display_route_color, DEFAULT_DISPLAY_ROUTE_COLOR);

    let nan_case = UserMapSettingsDto {
        basemap: Some(format!("  {}  ", "a".repeat(100))),
        is_3d: true,
        exaggeration: f64::NAN,
        layers: MapLayersSettings::default(),
        planning_route_color: "#12345".into(),
        display_route_color: "#A855F7".into(),
    }
    .sanitized();
    assert_eq!(nan_case.basemap.as_deref().map(str::len), Some(64));
    assert_eq!(nan_case.exaggeration, 1.3);
    assert_eq!(nan_case.planning_route_color, DEFAULT_PLANNING_ROUTE_COLOR);
    assert_eq!(nan_case.display_route_color, "#a855f7");
}

#[test]
fn patch_map_settings_preserves_untouched_fields() {
    let existing = UserMapSettingsDto {
        basemap: Some("opentopomap".into()),
        is_3d: false,
        exaggeration: 2.1,
        layers: MapLayersSettings {
            trails_vector: false,
            trails_hiking: true,
            hillshade: false,
            route: true,
            photos: false,
            show_all_routes: true,
        },
        planning_route_color: "#ec4899".into(),
        display_route_color: "#f97316".into(),
    };

    let patched = existing.apply_patch(MapSettingsPatch {
        planning_route_color: Some("#14B8A6".into()),
        display_route_color: Some("#0EA5E9".into()),
        ..Default::default()
    });

    assert_eq!(patched.basemap.as_deref(), Some("opentopomap"));
    assert!(!patched.is_3d);
    assert_eq!(patched.exaggeration, 2.1);
    assert!(!patched.layers.trails_vector);
    assert!(patched.layers.trails_hiking);
    assert!(patched.layers.show_all_routes);
    assert_eq!(patched.planning_route_color, "#14b8a6");
    assert_eq!(patched.display_route_color, "#0ea5e9");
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
