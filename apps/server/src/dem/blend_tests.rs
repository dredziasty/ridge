use super::*;

#[test]
fn grid_all_gugik_returns_gugik_unmodified() {
    let g = vec![Some(1000.0), Some(1100.0), Some(1200.0), Some(1300.0)];
    let t = vec![990.0; 4];
    let (out, src) = merge_and_feather_grid(2, 2, &g, &t, 3);
    assert_eq!(src, DemSourceUsed::Gugik);
    assert_eq!(out, vec![1000.0, 1100.0, 1200.0, 1300.0]);
}

#[test]
fn grid_no_gugik_returns_terrarium() {
    let g = vec![None; 4];
    let t = vec![500.0, 510.0, 520.0, 530.0];
    let (out, src) = merge_and_feather_grid(2, 2, &g, &t, 3);
    assert_eq!(src, DemSourceUsed::Terrarium);
    assert_eq!(out, t);
}

#[test]
fn grid_border_feathers_smoothly_without_affecting_interior() {
    let cols = 10;
    let rows = 1;
    let mut g = vec![None; cols];
    for slot in g.iter_mut().take(5) {
        *slot = Some(2004.0);
    }
    let t = vec![2000.0; cols];

    let (out, src) = merge_and_feather_grid(cols, rows, &g, &t, 3);
    assert_eq!(src, DemSourceUsed::Hybrid);

    assert!((out[0] - 2004.0).abs() < 1e-9);
    assert!((out[1] - 2004.0).abs() < 1e-9);
    assert!((out[2] - 2003.0).abs() < 1e-9);
    assert!((out[3] - 2002.0).abs() < 1e-9);
    assert!((out[4] - 2001.0).abs() < 1e-9);
    assert!((out[5] - 2000.0).abs() < 1e-9);
    assert!((out[9] - 2000.0).abs() < 1e-9);
}

#[test]
fn profile_hybrid_merges_and_smooths_boundary() {
    let g = vec![Some(2004.0), Some(2004.0), Some(2004.0), None, None];
    let mut t = HashMap::new();
    t.insert(1, 2000.0);
    t.insert(2, 2000.0);
    t.insert(3, 2000.0);
    t.insert(4, 2000.0);

    let (out, src) = merge_profile_samples(&g, &t, 2);
    assert_eq!(src, DemSourceUsed::Hybrid);
    assert!((out[0] - 2004.0).abs() < 1e-9);
    assert!((out[1] - (2.0 / 3.0 * 2004.0 + 1.0 / 3.0 * 2000.0)).abs() < 1e-9);
    assert!((out[2] - (1.0 / 3.0 * 2004.0 + 2.0 / 3.0 * 2000.0)).abs() < 1e-9);
    assert!((out[3] - 2000.0).abs() < 1e-9);
    assert!((out[4] - 2000.0).abs() < 1e-9);
}
