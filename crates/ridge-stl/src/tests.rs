use crate::{
    BaseShape, ColorOptions, HeightGrid, INLAY_BASE_STL_HEADER, INLAY_INSERT_STL_HEADER,
    InlayOptions, InlayPart, LabelOptions, LabelPlacement, MaterialMesh, MountType,
    PeakMarkerStyle, PeakMarkersOptions, build_bundle_readme, build_inlay_model,
    build_multicolor_inlay_model, build_tolerance_test_mesh, export_inlay_part_stl,
    generate_tolerance_test_stl, mesh_to_binary_stl, sanitize_filename,
};
use std::collections::HashMap;

type Key = [u32; 3];

fn vertex_key(v: [f32; 3]) -> Key {
    v.map(|c| if c == 0.0 { 0.0_f32 } else { c }.to_bits())
}

fn read_f32(bytes: &[u8], offset: usize) -> f32 {
    f32::from_le_bytes(bytes[offset..offset + 4].try_into().unwrap())
}

fn assert_watertight_mesh(mesh: &MaterialMesh, label: &str) {
    assert_eq!(mesh.positions.len(), mesh.triangle_count as usize * 9);
    let mut directed_edges: HashMap<(Key, Key), usize> = HashMap::new();
    let mut signed_volume = 0.0_f64;

    for tri in mesh.positions.chunks_exact(9) {
        let v0 = [tri[0], tri[1], tri[2]];
        let v1 = [tri[3], tri[4], tri[5]];
        let v2 = [tri[6], tri[7], tri[8]];

        let k0 = vertex_key(v0);
        let k1 = vertex_key(v1);
        let k2 = vertex_key(v2);
        for edge in [(k0, k1), (k1, k2), (k2, k0)] {
            assert_ne!(edge.0, edge.1, "Degenerate edge in {label}");
            *directed_edges.entry(edge).or_default() += 1;
        }

        let p0 = v0.map(f64::from);
        let p1 = v1.map(f64::from);
        let p2 = v2.map(f64::from);
        let cross = [
            p1[1] * p2[2] - p1[2] * p2[1],
            p1[2] * p2[0] - p1[0] * p2[2],
            p1[0] * p2[1] - p1[1] * p2[0],
        ];
        signed_volume += (p0[0] * cross[0] + p0[1] * cross[1] + p0[2] * cross[2]) / 6.0;
    }

    for (&(a, b), &count) in &directed_edges {
        assert_eq!(count, 1, "Duplicate directed edge in {label}");
        assert_eq!(
            directed_edges.get(&(b, a)).copied().unwrap_or(0),
            1,
            "Non-manifold / open edge in {label}"
        );
    }

    assert!(
        signed_volume > 0.0,
        "Signed volume must be positive for {label}, got {signed_volume}"
    );
}

fn assert_watertight_stl(bytes: &[u8], expected_size_mm: f64) {
    assert!(bytes.len() >= 84);
    let tri_count = u32::from_le_bytes(bytes[80..84].try_into().unwrap()) as usize;
    assert_eq!(bytes.len(), 84 + tri_count * 50);

    let mut min_v = [f32::INFINITY; 3];
    let mut max_v = [f32::NEG_INFINITY; 3];
    for i in 0..tri_count {
        let base = 84 + i * 50;
        for k in 0..3 {
            let v = [
                read_f32(bytes, base + 12 + k * 12),
                read_f32(bytes, base + 16 + k * 12),
                read_f32(bytes, base + 20 + k * 12),
            ];
            for axis in 0..3 {
                assert!(v[axis].is_finite());
                min_v[axis] = min_v[axis].min(v[axis]);
                max_v[axis] = max_v[axis].max(v[axis]);
            }
        }
    }

    assert_eq!(min_v[0], 0.0);
    assert_eq!(min_v[1], 0.0);
    assert_eq!(min_v[2], 0.0);
    let longer = f64::from(max_v[0].max(max_v[1]));
    assert!((longer - expected_size_mm).abs() < 1e-3);
}

fn sample_hill_grid() -> HeightGrid {
    let cols = 121;
    let rows = 91;
    let mut elevations_m = Vec::with_capacity(cols * rows);
    for r in 0..rows {
        for c in 0..cols {
            let u = c as f64 / (cols - 1) as f64;
            let v = r as f64 / (rows - 1) as f64;
            let elev =
                600.0 + 350.0 * (u * std::f64::consts::PI).sin() * (v * std::f64::consts::PI).sin();
            elevations_m.push(elev);
        }
    }
    HeightGrid {
        cols,
        rows,
        width_m: 4_000.0,
        depth_m: 3_000.0,
        elevations_m,
    }
}

#[test]
fn inlay_base_and_insert_are_both_watertight_with_out_and_back_route() {
    let grid = sample_hill_grid();
    let route = vec![
        [800.0, 700.0],
        [2_000.0, 1_500.0],
        [3_100.0, 2_200.0],
        [2_000.0, 1_500.0],
        [1_200.0, 2_100.0],
    ];

    let model = build_inlay_model(&grid, &route, &InlayOptions::default()).unwrap();
    assert!(model.base.triangle_count > 0);
    assert!(model.insert.triangle_count > 0);
    assert_watertight_mesh(&model.base, "inlay_base");
    assert_watertight_mesh(&model.insert, "inlay_insert");

    let base_stl = mesh_to_binary_stl(&model.base, "Ridge base").unwrap();
    assert_watertight_stl(&base_stl, 110.0);
}

#[test]
fn multicolor_inlay_all_parts_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![
        [800.0, 700.0],
        [2_000.0, 1_500.0],
        [3_100.0, 2_200.0],
        [2_000.0, 1_500.0],
    ];
    let colors = ColorOptions {
        rock_min_elevation_m: 840.0,
        rock_min_slope_deg: 20.0,
        water_level_pct: 12.0,
        ..ColorOptions::default()
    };

    let model =
        build_multicolor_inlay_model(&grid, &route, &InlayOptions::default(), &colors, None)
            .unwrap();

    for (i, label) in ["terrain", "rock", "water"].into_iter().enumerate() {
        assert!(
            model.base_parts[i].triangle_count > 0,
            "Expected non-empty {label}"
        );
        assert_watertight_mesh(&model.base_parts[i], label);
    }
    assert!(model.insert.triangle_count > 0);
    assert_watertight_mesh(&model.insert, "multicolor_inlay_insert");
}

#[cfg(feature = "threemf")]
#[test]
fn exports_valid_inlay_base_3mf_archive() {
    use crate::{MaterialPalette, export_inlay_base_3mf};

    let grid = sample_hill_grid();
    let route = vec![[800.0, 700.0], [3_100.0, 2_200.0]];
    let colors = ColorOptions {
        rock_min_elevation_m: 840.0,
        water_level_pct: 10.0,
        ..ColorOptions::default()
    };
    let model =
        build_multicolor_inlay_model(&grid, &route, &InlayOptions::default(), &colors, None)
            .unwrap();
    let bytes = export_inlay_base_3mf(&model, &MaterialPalette::default(), "Test Magnet").unwrap();

    let mut archive = zip::ZipArchive::new(std::io::Cursor::new(bytes)).unwrap();
    assert!(archive.by_name("[Content_Types].xml").is_ok());
    assert!(archive.by_name("_rels/.rels").is_ok());
    let mut model_xml = String::new();
    std::io::Read::read_to_string(
        &mut archive.by_name("3D/3dmodel.model").unwrap(),
        &mut model_xml,
    )
    .unwrap();
    assert!(model_xml.contains("<basematerials"));
    assert!(model_xml.contains("<components>"));
}

#[test]
fn all_base_shapes_and_keychain_hole_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![[1_200.0, 1_100.0], [2_000.0, 1_500.0], [2_800.0, 1_900.0]];

    for shape in [
        BaseShape::Rectangle,
        BaseShape::RoundedRect,
        BaseShape::Circle,
        BaseShape::Hexagon,
    ] {
        for keychain in [false, true] {
            let opts = InlayOptions {
                shape,
                corner_radius_mm: 10.0,
                keychain_hole_enabled: keychain,
                keychain_hole_diameter_mm: 4.5,
                ..InlayOptions::default()
            };
            let label = format!("{shape:?}_keychain_{keychain}");
            let model = build_inlay_model(&grid, &route, &opts).unwrap();
            assert_watertight_mesh(&model.base, &format!("single_{label}"));
            assert_watertight_mesh(&model.insert, &format!("insert_{label}"));
            assert!(model.base_volume_mm3 > 1000.0);
            assert!(model.insert_volume_mm3 > 10.0);

            let colors = ColorOptions {
                rock_min_elevation_m: 840.0,
                water_level_pct: 12.0,
                ..ColorOptions::default()
            };
            let mc = build_multicolor_inlay_model(&grid, &route, &opts, &colors, None).unwrap();
            for (i, mat) in ["terrain", "rock", "water"].into_iter().enumerate() {
                if mc.base_parts[i].triangle_count > 0 {
                    assert_watertight_mesh(&mc.base_parts[i], &format!("mc_{mat}_{label}"));
                }
            }
            assert!(mc.base_volume_mm3 > 1000.0);
        }
    }
}

#[test]
fn text_labels_front_plaque_and_bottom_deboss_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![[1_200.0, 1_100.0], [2_000.0, 1_500.0], [2_800.0, 1_900.0]];

    for placement in [LabelPlacement::FrontPlaque, LabelPlacement::BottomDeboss] {
        let opts = InlayOptions {
            shape: BaseShape::RoundedRect,
            label: LabelOptions {
                enabled: true,
                title: "Śnieżka 1603 m".into(),
                subtitle: "14.2 km · +980 m".into(),
                placement,
                font_size_mm: 5.5,
                depth_mm: 0.7,
            },
            ..InlayOptions::default()
        };

        let single = build_inlay_model(&grid, &route, &opts).unwrap();
        assert_watertight_mesh(&single.base, &format!("single_label_{placement:?}"));

        let colors = ColorOptions {
            rock_min_elevation_m: 840.0,
            water_level_pct: 10.0,
            ..ColorOptions::default()
        };
        let mc = build_multicolor_inlay_model(&grid, &route, &opts, &colors, None).unwrap();
        for (i, mat) in ["terrain", "rock", "water", "label"].into_iter().enumerate() {
            if mc.base_parts[i].triangle_count > 0 {
                assert_watertight_mesh(&mc.base_parts[i], &format!("mc_{mat}_{placement:?}"));
            }
        }
        if placement == LabelPlacement::FrontPlaque {
            assert!(mc.base_parts[3].triangle_count > 0);
        }
    }
}

#[test]
fn all_mount_types_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![[1_000.0, 900.0], [2_000.0, 1_500.0], [3_000.0, 2_100.0]];

    for mount_type in [
        MountType::None,
        MountType::MagnetCenter,
        MountType::MagnetDual,
        MountType::MagnetQuad,
        MountType::Keyhole,
    ] {
        for shape in [
            BaseShape::Rectangle,
            BaseShape::RoundedRect,
            BaseShape::Circle,
            BaseShape::Hexagon,
        ] {
            let opts = InlayOptions {
                size_mm: 150.0,
                base_mm: 6.5,
                shape,
                mount_type: Some(mount_type),
                magnet_enabled: mount_type.is_magnet(),
                magnet_diameter_mm: 10.0,
                magnet_depth_mm: 2.2,
                label: LabelOptions {
                    enabled: true,
                    title: "Rysy 2499 m".into(),
                    subtitle: "12.4 km".into(),
                    placement: LabelPlacement::BottomDeboss,
                    font_size_mm: 5.0,
                    depth_mm: 0.6,
                },
                ..InlayOptions::default()
            };
            let tag = format!("{mount_type:?}_{shape:?}");
            let single = build_inlay_model(&grid, &route, &opts).unwrap();
            assert_watertight_mesh(&single.base, &format!("single_{tag}"));
            assert_watertight_mesh(&single.insert, &format!("insert_{tag}"));
            assert_eq!(
                single.dfm.mount_pockets_placed,
                mount_type.requested_pocket_count(),
                "Expected all pockets placed for {tag}"
            );

            let mc = build_multicolor_inlay_model(
                &grid,
                &route,
                &opts,
                &ColorOptions::default(),
                None,
            )
            .unwrap();
            for (i, mat) in ["terrain", "rock", "water", "label"].into_iter().enumerate() {
                if mc.base_parts[i].triangle_count > 0 {
                    assert_watertight_mesh(&mc.base_parts[i], &format!("mc_{mat}_{tag}"));
                }
            }
        }
    }
}

#[test]
fn mount_backward_compatibility_serde() {
    let legacy_on: InlayOptions =
        serde_json::from_str(r#"{"magnet_enabled": true}"#).unwrap();
    assert_eq!(legacy_on.effective_mount_type(), MountType::MagnetCenter);

    let legacy_off: InlayOptions =
        serde_json::from_str(r#"{"magnet_enabled": false}"#).unwrap();
    assert_eq!(legacy_off.effective_mount_type(), MountType::None);

    let explicit: InlayOptions =
        serde_json::from_str(r#"{"magnet_enabled": false, "mount_type": "keyhole"}"#).unwrap();
    assert_eq!(explicit.effective_mount_type(), MountType::Keyhole);
}

#[test]
fn dfm_metrics_detect_thin_wall_and_label_collision() {
    let grid = sample_hill_grid();
    let route = vec![[800.0, 1_500.0], [2_000.0, 1_500.0], [3_200.0, 1_500.0]];

    let risky = InlayOptions {
        size_mm: 70.0,
        base_mm: 3.5,
        z_scale: 4.5,
        insert_width_mm: 1.4,
        clearance_mm: 0.05,
        mount_type: Some(MountType::MagnetCenter),
        magnet_diameter_mm: 24.0,
        magnet_depth_mm: 3.0,
        label: LabelOptions {
            enabled: true,
            title: "Bardzo Długi Napis".into(),
            subtitle: "15.0 km · +1200 m".into(),
            placement: LabelPlacement::BottomDeboss,
            font_size_mm: 8.5,
            depth_mm: 0.8,
        },
        ..InlayOptions::default()
    };

    let model = build_inlay_model(&grid, &route, &risky).unwrap();
    assert_watertight_mesh(&model.base, "risky_dfm_base");
    assert!(model.dfm.base_auto_thickened);
    assert!(model.dfm.groove_over_mount);
    assert!(
        model.dfm.requested_wall_above_mount_mm.unwrap() < 0.4,
        "Expected critical thin requested wall, got {:?}",
        model.dfm.requested_wall_above_mount_mm
    );
    assert!(model.dfm.label_mount_overlap);
    assert!(model.dfm.insert_width_mm < 1.6);
    assert!(model.dfm.max_slope_deg > 10.0);
}

#[test]
fn tolerance_test_stl_is_watertight_and_compact() {
    for mount_type in [MountType::None, MountType::MagnetCenter, MountType::Keyhole] {
        let opts = InlayOptions {
            mount_type: Some(mount_type),
            magnet_enabled: mount_type.is_magnet(),
            magnet_diameter_mm: 10.0,
            magnet_depth_mm: 2.2,
            insert_width_mm: 2.4,
            clearance_mm: 0.2,
            protrude_mm: 0.6,
            ..InlayOptions::default()
        };
        let (mesh, dims) = build_tolerance_test_mesh(&opts).unwrap();
        assert_watertight_mesh(&mesh, &format!("tolerance_test_{mount_type:?}"));
        assert!(dims[1] >= 25.0 && dims[1] <= 30.0);
        assert!(dims[0] > dims[1] + 5.0);

        let stl = generate_tolerance_test_stl(&opts).unwrap();
        assert!(stl.len() > 84);
    }
}

#[test]
fn minimum_4mm_magnet_mounts_and_tolerance_test_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![[1_000.0, 900.0], [2_000.0, 1_500.0], [3_000.0, 2_100.0]];

    for mount_type in [
        MountType::MagnetCenter,
        MountType::MagnetDual,
        MountType::MagnetQuad,
    ] {
        let opts = InlayOptions {
            size_mm: 120.0,
            base_mm: 6.0,
            mount_type: Some(mount_type),
            magnet_enabled: true,
            magnet_diameter_mm: 4.0,
            magnet_depth_mm: 2.0,
            ..InlayOptions::default()
        };
        opts.validate().expect("4 mm magnet diameter must be valid");
        let model = build_inlay_model(&grid, &route, &opts).unwrap();
        assert_watertight_mesh(&model.base, &format!("magnet_4mm_{mount_type:?}"));
        assert_eq!(
            model.dfm.mount_pockets_placed,
            mount_type.requested_pocket_count(),
            "Expected all 4 mm pockets placed for {mount_type:?}"
        );
    }

    let test_opts = InlayOptions {
        mount_type: Some(MountType::MagnetCenter),
        magnet_enabled: true,
        magnet_diameter_mm: 4.0,
        magnet_depth_mm: 2.0,
        ..InlayOptions::default()
    };
    let (tol_mesh, _) = build_tolerance_test_mesh(&test_opts).unwrap();
    assert_watertight_mesh(&tol_mesh, "tolerance_test_magnet_4mm");
}

#[test]
fn peak_markers_on_route_and_off_route_are_watertight() {
    let grid = sample_hill_grid();
    let route = vec![[800.0, 1_500.0], [2_000.0, 1_500.0], [3_200.0, 1_500.0]];

    for style in [
        PeakMarkerStyle::Cone,
        PeakMarkerStyle::Cross,
        PeakMarkerStyle::Pin,
    ] {
        let opts = InlayOptions {
            peak_markers: PeakMarkersOptions {
                enabled: true,
                style,
                height_mm: 2.8,
                size_mm: 2.8,
                // First point directly on route, second off-route, third near groove lip
                points_local_m: vec![[2_000.0, 1_500.0], [1_200.0, 2_300.0], [2_000.0, 1_560.0]],
                points_geo: Vec::new(),
            },
            ..InlayOptions::default()
        };
        let single = build_inlay_model(&grid, &route, &opts).unwrap();
        assert_watertight_mesh(&single.base, &format!("markers_base_{style:?}"));
        assert_watertight_mesh(&single.insert, &format!("markers_insert_{style:?}"));

        let mc = build_multicolor_inlay_model(
            &grid,
            &route,
            &opts,
            &ColorOptions::default(),
            None,
        )
        .unwrap();
        assert!(
            mc.base_parts[3].triangle_count > 0,
            "Off-route marker should populate Label part for 3MF"
        );
        for (i, mat) in ["terrain", "rock", "water", "label"].into_iter().enumerate() {
            if mc.base_parts[i].triangle_count > 0 {
                assert_watertight_mesh(&mc.base_parts[i], &format!("mc_markers_{mat}_{style:?}"));
            }
        }
        assert_watertight_mesh(&mc.insert, &format!("mc_markers_insert_{style:?}"));
    }
}

#[test]
fn sanitize_filename_transliterates_polish_and_handles_edge_cases() {
    assert_eq!(
        sanitize_filename("Śnieżka — Źródlana Łąka (1603m)!"),
        "sniezka-zrodlana-laka-1603m"
    );
    assert_eq!(sanitize_filename("ĄĆĘŁŃÓŚŹŻ"), "acelnoszz");
    assert_eq!(sanitize_filename(""), "ridge-route");
    assert_eq!(sanitize_filename("   ---   "), "ridge-route");
    assert_eq!(sanitize_filename("🏔️✨"), "ridge-route");

    let long_name = "a".repeat(90);
    assert_eq!(sanitize_filename(&long_name).len(), 64);
}

#[test]
fn build_bundle_readme_matches_expected_format_for_mounts_and_modes() {
    let cases = [
        (MountType::None, false, "brak (płaski spód)", "nie"),
        (
            MountType::MagnetCenter,
            false,
            "1× magnes centralny (Ø10.0 mm × 2.2 mm)",
            "nie",
        ),
        (
            MountType::MagnetDual,
            true,
            "2× magnesy symetrycznie (Ø10.0 mm × 2.2 mm)",
            "tak (Ø4.5 mm)",
        ),
        (
            MountType::MagnetQuad,
            false,
            "4× magnesy w narożnikach (Ø10.0 mm × 2.2 mm)",
            "nie",
        ),
        (
            MountType::Keyhole,
            true,
            "wieszak ścienny (keyhole slot pod wkręt/gwóźdź, bez podpór)",
            "tak (Ø4.5 mm)",
        ),
    ];

    for (mount_type, keychain, expected_mount, expected_keychain) in cases {
        let opts = InlayOptions {
            mount_type: Some(mount_type),
            magnet_enabled: mount_type.is_magnet(),
            keychain_hole_enabled: keychain,
            keychain_hole_diameter_mm: 4.5,
            ..InlayOptions::default()
        };
        let readme = build_bundle_readme(
            "Rysy 2499m",
            "rysy-2499m",
            "rysy-2499m-mapa.3mf",
            true,
            [110.0, 82.5, 14.3],
            50_000.0,
            2_000.0,
            &opts,
        );
        assert!(readme.contains("Ridge — Paczka do druku 3D\n"));
        assert!(readme.contains("Trasa: Rysy 2499m\n"));
        assert!(readme.contains("Tryb: Wielokolorowy (3MF / AMS)\n"));
        assert!(readme.contains("Wymiary: 110.0 x 82.5 x 14.3 mm\n"));
        assert!(readme.contains("- rysy-2499m-mapa.3mf (baza terenu z rowkiem)\n"));
        assert!(readme.contains("- rysy-2499m-trasa.stl (wyjmowana wkładka trasy)\n"));
        assert!(readme.contains(&format!("- Magnes od spodu: {expected_mount}\n")));
        assert!(readme.contains(&format!("- Oczko na brelok: {expected_keychain}\n")));
    }

    let single_readme = build_bundle_readme(
        "Babia Góra",
        "babia-gora",
        "babia-gora-mapa.stl",
        false,
        [100.0, 100.0, 12.0],
        40_000.0,
        1_500.0,
        &InlayOptions::default(),
    );
    assert!(single_readme.contains("Tryb: Jednokolorowy (STL)\n"));
    assert!(single_readme.contains("- babia-gora-mapa.stl (baza terenu z rowkiem)\n"));
}

#[test]
fn export_inlay_part_stl_matches_direct_model_serialization() {
    let grid = sample_hill_grid();
    let route = vec![[800.0, 700.0], [2_000.0, 1_500.0], [3_100.0, 2_200.0]];
    let opts = InlayOptions::default();

    let model = build_inlay_model(&grid, &route, &opts).unwrap();
    let expected_base = mesh_to_binary_stl(&model.base, INLAY_BASE_STL_HEADER).unwrap();
    let expected_insert = mesh_to_binary_stl(&model.insert, INLAY_INSERT_STL_HEADER).unwrap();

    let base = export_inlay_part_stl(&grid, &route, InlayPart::Base, &opts).unwrap();
    let insert = export_inlay_part_stl(&grid, &route, InlayPart::Insert, &opts).unwrap();

    assert_eq!(base.triangle_count, model.base.triangle_count);
    assert_eq!(base.bytes, expected_base);
    assert_eq!(insert.triangle_count, model.insert.triangle_count);
    assert_eq!(insert.bytes, expected_insert);
}

#[cfg(feature = "threemf")]
#[test]
fn pack_bundle_zip_writes_deflated_entries_verbatim() {
    use crate::pack_bundle_zip;
    use std::io::{Cursor, Read as _};

    let base_bytes = b"mock-base-payload-0123456789";
    let insert_bytes = b"mock-insert-payload-abcdefgh";
    let readme = "Ridge — Paczka do druku 3D\nTest\n";

    let archive_bytes =
        pack_bundle_zip("sniezka-mapa.3mf", base_bytes, "sniezka", insert_bytes, readme).unwrap();
    let mut archive = zip::ZipArchive::new(Cursor::new(archive_bytes)).unwrap();
    assert_eq!(archive.len(), 3);

    let mut got_base = Vec::new();
    archive
        .by_name("sniezka-mapa.3mf")
        .unwrap()
        .read_to_end(&mut got_base)
        .unwrap();
    assert_eq!(got_base, base_bytes);

    let mut got_insert = Vec::new();
    archive
        .by_name("sniezka-trasa.stl")
        .unwrap()
        .read_to_end(&mut got_insert)
        .unwrap();
    assert_eq!(got_insert, insert_bytes);

    let mut got_readme = String::new();
    archive
        .by_name("druk-info.txt")
        .unwrap()
        .read_to_string(&mut got_readme)
        .unwrap();
    assert_eq!(got_readme, readme);
}

#[cfg(feature = "threemf")]
#[test]
fn export_inlay_bundle_zip_matches_3mf_stl_and_readme_parity() {
    use crate::{MaterialPalette, export_inlay_base_3mf, export_inlay_bundle_zip};
    use std::io::{Cursor, Read as _};

    let grid = sample_hill_grid();
    let route = vec![[800.0, 700.0], [2_000.0, 1_500.0], [3_100.0, 2_200.0]];
    let opts = InlayOptions {
        label: LabelOptions {
            enabled: true,
            title: "Śnieżka".into(),
            subtitle: "14 km".into(),
            placement: LabelPlacement::FrontPlaque,
            font_size_mm: 5.5,
            depth_mm: 0.7,
        },
        ..InlayOptions::default()
    };
    let colors = ColorOptions {
        rock_min_elevation_m: 840.0,
        water_level_pct: 12.0,
        ..ColorOptions::default()
    };
    let palette = MaterialPalette {
        terrain: "#1a2b3c".into(),
        rock: "#445566aa".into(),
        water: "not-a-color".into(),
        label: "#ffffff".into(),
    };
    let route_name = "Śnieżka & \"Karkonosze\" <1603m>";
    let slug = sanitize_filename(route_name);

    // Multicolor bundle parity
    let expected_mc = build_multicolor_inlay_model(&grid, &route, &opts, &colors, None).unwrap();
    let expected_3mf = export_inlay_base_3mf(&expected_mc, &palette, route_name).unwrap();
    let expected_mc_insert =
        mesh_to_binary_stl(&expected_mc.insert, INLAY_INSERT_STL_HEADER).unwrap();
    let expected_mc_readme = build_bundle_readme(
        route_name,
        &slug,
        &format!("{slug}-mapa.3mf"),
        true,
        expected_mc.dimensions_mm,
        expected_mc.base_volume_mm3,
        expected_mc.insert_volume_mm3,
        &opts,
    );

    let mc_zip_bytes = export_inlay_bundle_zip(
        &grid, &route, route_name, true, &opts, &colors, &palette, None,
    )
    .unwrap();
    let mut mc_zip = zip::ZipArchive::new(Cursor::new(mc_zip_bytes)).unwrap();
    assert_eq!(mc_zip.len(), 3);

    let mut bundled_3mf = Vec::new();
    mc_zip
        .by_name(&format!("{slug}-mapa.3mf"))
        .unwrap()
        .read_to_end(&mut bundled_3mf)
        .unwrap();
    assert_eq!(bundled_3mf, expected_3mf);

    let mut bundled_insert = Vec::new();
    mc_zip
        .by_name(&format!("{slug}-trasa.stl"))
        .unwrap()
        .read_to_end(&mut bundled_insert)
        .unwrap();
    assert_eq!(bundled_insert, expected_mc_insert);

    let mut bundled_readme = String::new();
    mc_zip
        .by_name("druk-info.txt")
        .unwrap()
        .read_to_string(&mut bundled_readme)
        .unwrap();
    assert_eq!(bundled_readme, expected_mc_readme);

    // Inspect 3MF XML material colors, XML escaping, and all 4 material objects
    let mut mf_archive = zip::ZipArchive::new(Cursor::new(bundled_3mf)).unwrap();
    let mut model_xml = String::new();
    mf_archive
        .by_name("3D/3dmodel.model")
        .unwrap()
        .read_to_string(&mut model_xml)
        .unwrap();
    assert!(model_xml.contains("<base name=\"Ziemia\" displaycolor=\"#1A2B3CFF\"/>"));
    assert!(model_xml.contains("<base name=\"Skaly\" displaycolor=\"#445566AA\"/>"));
    assert!(model_xml.contains("<base name=\"Woda\" displaycolor=\"#CCCCCCFF\"/>"));
    assert!(model_xml.contains("<base name=\"Napis\" displaycolor=\"#FFFFFFFF\"/>"));
    assert!(model_xml.contains("name=\"Śnieżka &amp; &quot;Karkonosze&quot; &lt;1603m&gt;\""));
    for cid in [2, 3, 4, 5] {
        assert!(
            model_xml.contains(&format!("<component objectid=\"{cid}\"/>")),
            "Missing component objectid {cid} in 3MF XML"
        );
    }

    // Single-color bundle parity
    let expected_single = build_inlay_model(&grid, &route, &opts).unwrap();
    let expected_single_base =
        mesh_to_binary_stl(&expected_single.base, INLAY_BASE_STL_HEADER).unwrap();
    let expected_single_insert =
        mesh_to_binary_stl(&expected_single.insert, INLAY_INSERT_STL_HEADER).unwrap();
    let expected_single_readme = build_bundle_readme(
        route_name,
        &slug,
        &format!("{slug}-mapa.stl"),
        false,
        expected_single.dimensions_mm,
        expected_single.base_volume_mm3,
        expected_single.insert_volume_mm3,
        &opts,
    );

    let single_zip_bytes = export_inlay_bundle_zip(
        &grid, &route, route_name, false, &opts, &colors, &palette, None,
    )
    .unwrap();
    let mut single_zip = zip::ZipArchive::new(Cursor::new(single_zip_bytes)).unwrap();
    assert_eq!(single_zip.len(), 3);

    let mut got_single_base = Vec::new();
    single_zip
        .by_name(&format!("{slug}-mapa.stl"))
        .unwrap()
        .read_to_end(&mut got_single_base)
        .unwrap();
    assert_eq!(got_single_base, expected_single_base);

    let mut got_single_insert = Vec::new();
    single_zip
        .by_name(&format!("{slug}-trasa.stl"))
        .unwrap()
        .read_to_end(&mut got_single_insert)
        .unwrap();
    assert_eq!(got_single_insert, expected_single_insert);

    let mut got_single_readme = String::new();
    single_zip
        .by_name("druk-info.txt")
        .unwrap()
        .read_to_string(&mut got_single_readme)
        .unwrap();
    assert_eq!(got_single_readme, expected_single_readme);
}
