use super::context::InlayContext;
use crate::{ColorOptions, HeightGrid};

/// Classifies cells into `0 = Terrain`, `1 = Rock`, `2 = Water`, `3 = fully inside groove`.
pub(super) fn classify_base_cells(
    grid: &HeightGrid,
    ctx: &InlayContext,
    colors: &ColorOptions,
    water_mask: Option<&[u8]>,
) -> Vec<u8> {
    let cell_cols = grid.cols - 1;
    let cell_rows = grid.rows - 1;
    let dx_m = grid.width_m / cell_cols as f64;
    let dy_m = grid.depth_m / cell_rows as f64;
    let elev_span = (ctx.max_elev - ctx.min_elev).max(1.0);
    let fallback_water_max_m = ctx.min_elev + elev_span * (colors.water_level_pct / 100.0);

    let mut cell_mat = vec![0_u8; cell_cols * cell_rows];

    for r in 0..cell_rows {
        let row0 = r * grid.cols;
        let row1 = (r + 1) * grid.cols;
        for c in 0..cell_cols {
            let cell_idx = r * cell_cols + c;
            let all_in_groove = ctx.f_groove[row0 + c] < 0.0
                && ctx.f_groove[row0 + c + 1] < 0.0
                && ctx.f_groove[row1 + c + 1] < 0.0
                && ctx.f_groove[row1 + c] < 0.0;
            if all_in_groove {
                cell_mat[cell_idx] = 3;
                continue;
            }

            let h00 = grid.elevations_m[row0 + c];
            let h10 = grid.elevations_m[row0 + c + 1];
            let h11 = grid.elevations_m[row1 + c + 1];
            let h01 = grid.elevations_m[row1 + c];
            let h_avg = 0.25 * (h00 + h10 + h11 + h01);
            let dz_dx = ((h10 + h11) - (h00 + h01)) * 0.5 / dx_m;
            let dz_dy = ((h01 + h11) - (h00 + h10)) * 0.5 / dy_m;
            let slope_deg = (dz_dx * dz_dx + dz_dy * dz_dy).sqrt().atan().to_degrees();

            if colors.enable_water {
                let is_water = match water_mask {
                    Some(mask) => mask[cell_idx] != 0,
                    None => {
                        colors.water_level_pct > 0.0
                            && h_avg <= fallback_water_max_m
                            && slope_deg <= 8.0
                    }
                };
                if is_water {
                    cell_mat[cell_idx] = 2;
                    continue;
                }
            }

            if colors.enable_rock
                && (h_avg >= colors.rock_min_elevation_m || slope_deg >= colors.rock_min_slope_deg)
            {
                cell_mat[cell_idx] = 1;
            }
        }
    }

    remove_base_pinches(&mut cell_mat, cell_cols, cell_rows);
    cell_mat
}

fn remove_base_pinches(cells: &mut [u8], cols: usize, rows: usize) {
    if cols < 2 || rows < 2 {
        return;
    }

    for _ in 0..32 {
        let mut changed = false;
        for r in 0..(rows - 1) {
            for c in 0..(cols - 1) {
                let i00 = r * cols + c;
                let i10 = r * cols + (c + 1);
                let i01 = (r + 1) * cols + c;
                let i11 = (r + 1) * cols + (c + 1);

                let a = cells[i00];
                let b = cells[i10];
                let d = cells[i01];
                let e = cells[i11];

                if a < 3 && a == e && b != a && d != a {
                    if b < a {
                        cells[i10] = a;
                    } else if d < a {
                        cells[i01] = a;
                    } else if b < 3 && d < 3 {
                        cells[i00] = b.min(d);
                    } else if b < 3 {
                        cells[i00] = b;
                    } else if d < 3 {
                        cells[i00] = d;
                    } else {
                        cells[i00] = 0;
                    }
                    changed = true;
                    continue;
                }

                if b < 3 && b == d && a != b && e != b {
                    if a < b {
                        cells[i00] = b;
                    } else if e < b {
                        cells[i11] = b;
                    } else if a < 3 && e < 3 {
                        cells[i10] = a.min(e);
                    } else if a < 3 {
                        cells[i10] = a;
                    } else if e < 3 {
                        cells[i10] = e;
                    } else {
                        cells[i10] = 0;
                    }
                    changed = true;
                }
            }
        }
        if !changed {
            break;
        }
    }
}
