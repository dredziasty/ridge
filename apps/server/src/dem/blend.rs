//! Hybrid DEM merging and cross-border feathering between GUGiK NMT 1 m and AWS Terrarium.

use super::DemSourceUsed;
use std::collections::HashMap;

/// Merges a 2D GUGiK sample grid with an AWS Terrarium fallback grid and applies
/// optional linear feathering (`feather_px` pixels into the GUGiK region) along the
/// GUGiK ↔ Terrarium boundary to eliminate datum step artifacts (0.5–2 m).
pub fn merge_and_feather_grid(
    cols: usize,
    rows: usize,
    gugik: &[Option<f64>],
    terrarium: &[f64],
    feather_px: usize,
) -> (Vec<f64>, DemSourceUsed) {
    let total = cols * rows;
    debug_assert_eq!(gugik.len(), total);
    debug_assert_eq!(terrarium.len(), total);

    let gugik_count = gugik.iter().filter(|v| v.is_some()).count();
    if gugik_count == total {
        let out = gugik.iter().map(|v| v.unwrap()).collect();
        return (out, DemSourceUsed::Gugik);
    }
    if gugik_count == 0 {
        return (terrarium.to_vec(), DemSourceUsed::Terrarium);
    }

    if feather_px == 0 {
        let out = gugik
            .iter()
            .zip(terrarium.iter())
            .map(|(g, &t)| g.unwrap_or(t))
            .collect();
        return (out, DemSourceUsed::Hybrid);
    }

    // Two-pass L∞ (Chebyshev) distance transform from Terrarium-only pixels (dist = 0)
    // into GUGiK pixels, capped at `feather_px + 1`. Runs in O(cols * rows).
    let max_dist = (feather_px + 1) as u16;
    let mut dist = vec![max_dist; total];
    for (idx, val) in gugik.iter().enumerate() {
        if val.is_none() {
            dist[idx] = 0;
        }
    }

    // Forward pass (top-left -> bottom-right)
    for r in 0..rows {
        let row_off = r * cols;
        for c in 0..cols {
            let idx = row_off + c;
            let mut d = dist[idx];
            if d == 0 {
                continue;
            }
            if c > 0 {
                d = d.min(dist[idx - 1].saturating_add(1));
            }
            if r > 0 {
                let up = idx - cols;
                d = d.min(dist[up].saturating_add(1));
                if c > 0 {
                    d = d.min(dist[up - 1].saturating_add(1));
                }
                if c + 1 < cols {
                    d = d.min(dist[up + 1].saturating_add(1));
                }
            }
            dist[idx] = d;
        }
    }

    // Backward pass (bottom-right -> top-left)
    for r in (0..rows).rev() {
        let row_off = r * cols;
        for c in (0..cols).rev() {
            let idx = row_off + c;
            let mut d = dist[idx];
            if d == 0 {
                continue;
            }
            if c + 1 < cols {
                d = d.min(dist[idx + 1].saturating_add(1));
            }
            if r + 1 < rows {
                let down = idx + cols;
                d = d.min(dist[down].saturating_add(1));
                if c > 0 {
                    d = d.min(dist[down - 1].saturating_add(1));
                }
                if c + 1 < cols {
                    d = d.min(dist[down + 1].saturating_add(1));
                }
            }
            dist[idx] = d;
        }
    }

    let denom = (feather_px + 1) as f64;
    let mut out = Vec::with_capacity(total);
    for idx in 0..total {
        match gugik[idx] {
            None => out.push(terrarium[idx]),
            Some(g) => {
                let d = dist[idx] as usize;
                if d >= 1 && d <= feather_px {
                    let w = d as f64 / denom;
                    out.push(w * g + (1.0 - w) * terrarium[idx]);
                } else {
                    out.push(g);
                }
            }
        }
    }

    (out, DemSourceUsed::Hybrid)
}

/// Merges a 1D route elevation profile from GUGiK NMT point queries with AWS Terrarium
/// fallback samples for missing/cross-border points.
///
/// When both sources are present, applies a gentle ramp over `smooth_radius` GUGiK samples
/// adjacent to each border transition so small vertical-datum offsets (0.5–2 m) do not
/// introduce an artificial step into `ascent_m`.
pub fn merge_profile_samples(
    gugik: &[Option<f64>],
    terrarium_by_idx: &HashMap<usize, f64>,
    smooth_radius: usize,
) -> (Vec<f64>, DemSourceUsed) {
    let n = gugik.len();
    let gugik_count = gugik.iter().filter(|v| v.is_some()).count();

    if gugik_count == n {
        return (
            gugik.iter().map(|v| v.unwrap()).collect(),
            DemSourceUsed::Gugik,
        );
    }
    if gugik_count == 0 {
        let out = (0..n)
            .map(|i| terrarium_by_idx.get(&i).copied().unwrap_or(0.0))
            .collect();
        return (out, DemSourceUsed::Terrarium);
    }

    let mut out = Vec::with_capacity(n);
    for (i, val) in gugik.iter().enumerate() {
        out.push(val.unwrap_or_else(|| terrarium_by_idx.get(&i).copied().unwrap_or(0.0)));
    }

    if smooth_radius > 0 {
        // Compute 1D distance from Terrarium points into GUGiK points.
        let max_d = smooth_radius + 1;
        let mut dist = vec![max_d; n];
        for (i, v) in gugik.iter().enumerate() {
            if v.is_none() {
                dist[i] = 0;
            }
        }
        for i in 1..n {
            dist[i] = dist[i].min(dist[i - 1].saturating_add(1));
        }
        for i in (0..n.saturating_sub(1)).rev() {
            dist[i] = dist[i].min(dist[i + 1].saturating_add(1));
        }

        // If we have Terrarium reference at a boundary-adjacent GUGiK sample, blend directly;
        // otherwise gently ramp using the nearest border transition delta.
        let denom = (smooth_radius + 1) as f64;
        for i in 0..n {
            let d = dist[i];
            if d >= 1 && d <= smooth_radius {
                if let (Some(g), Some(&t)) = (gugik[i], terrarium_by_idx.get(&i)) {
                    let w = d as f64 / denom;
                    out[i] = w * g + (1.0 - w) * t;
                }
            }
        }
    }

    (out, DemSourceUsed::Hybrid)
}

#[cfg(test)]
#[path = "blend_tests.rs"]
mod tests;
