use std::collections::{HashMap, HashSet};
use std::hash::{BuildHasherDefault, Hasher};

#[derive(Default)]
pub(crate) struct FxHasher {
    hash: u64,
}

impl Hasher for FxHasher {
    #[inline]
    fn finish(&self) -> u64 {
        self.hash
    }

    #[inline]
    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.hash = self.hash.rotate_left(5) ^ u64::from(b);
            self.hash = self.hash.wrapping_mul(0x517cc1b727220a95);
        }
    }

    #[inline]
    fn write_u64(&mut self, i: u64) {
        self.hash = (self.hash.rotate_left(5) ^ i).wrapping_mul(0x517cc1b727220a95);
    }
}

pub(crate) type FastHasher = BuildHasherDefault<FxHasher>;
pub(crate) type FastEdgeMap<V> = HashMap<u64, V, FastHasher>;
pub(crate) type FastEdgeSet = HashSet<u64, FastHasher>;

#[inline]
pub(crate) fn edge_key(u: u32, v: u32) -> u64 {
    ((u as u64) << 32) | (v as u64)
}

#[inline]
pub(crate) fn unpack_edge(key: u64) -> (u32, u32) {
    ((key >> 32) as u32, key as u32)
}

#[derive(Debug, Clone, Copy)]
pub(crate) struct Point2D {
    pub x: f32,
    pub y: f32,
    pub z: f32,
}

struct PointCache<'a> {
    cols: usize,
    cell_cols: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    z_values: &'a [f64],
    field: &'a [f64],
    horiz_offset: usize,
    vert_offset: usize,
    slot_to_pt: Vec<u32>,
    points: Vec<Point2D>,
}

impl<'a> PointCache<'a> {
    fn new(
        cols: usize,
        rows: usize,
        step_x_mm: f64,
        step_y_mm: f64,
        z_values: &'a [f64],
        field: &'a [f64],
        build_outside: bool,
    ) -> Self {
        let cell_cols = cols - 1;
        let cell_rows = rows - 1;
        let corner_count = cols * rows;
        let horiz_count = cell_cols * rows;
        let vert_count = cols * cell_rows;

        Self {
            cols,
            cell_cols,
            step_x_mm,
            step_y_mm,
            z_values,
            field,
            horiz_offset: corner_count,
            vert_offset: corner_count + horiz_count,
            slot_to_pt: vec![u32::MAX; corner_count + horiz_count + vert_count],
            points: Vec::with_capacity(if build_outside {
                corner_count + 1024
            } else {
                4096
            }),
        }
    }

    #[inline]
    fn corner(&mut self, c: usize, r: usize) -> u32 {
        let slot = r * self.cols + c;
        let existing = self.slot_to_pt[slot];
        if existing != u32::MAX {
            return existing;
        }
        let id = self.points.len() as u32;
        self.points.push(Point2D {
            x: (c as f64 * self.step_x_mm) as f32,
            y: (r as f64 * self.step_y_mm) as f32,
            z: self.z_values[slot] as f32,
        });
        self.slot_to_pt[slot] = id;
        id
    }

    #[inline]
    fn horiz_edge(&mut self, c: usize, r: usize) -> u32 {
        let slot = self.horiz_offset + r * self.cell_cols + c;
        let existing = self.slot_to_pt[slot];
        if existing != u32::MAX {
            return existing;
        }
        let i0 = r * self.cols + c;
        let i1 = i0 + 1;
        let t = crossing_t(self.field[i0], self.field[i1]);
        let id = self.points.len() as u32;
        self.points.push(Point2D {
            x: ((c as f64 + t) * self.step_x_mm) as f32,
            y: (r as f64 * self.step_y_mm) as f32,
            z: (self.z_values[i0] + (self.z_values[i1] - self.z_values[i0]) * t) as f32,
        });
        self.slot_to_pt[slot] = id;
        id
    }

    #[inline]
    fn vert_edge(&mut self, c: usize, r: usize) -> u32 {
        let slot = self.vert_offset + r * self.cols + c;
        let existing = self.slot_to_pt[slot];
        if existing != u32::MAX {
            return existing;
        }
        let i0 = r * self.cols + c;
        let i1 = (r + 1) * self.cols + c;
        let t = crossing_t(self.field[i0], self.field[i1]);
        let id = self.points.len() as u32;
        self.points.push(Point2D {
            x: (c as f64 * self.step_x_mm) as f32,
            y: ((r as f64 + t) * self.step_y_mm) as f32,
            z: (self.z_values[i0] + (self.z_values[i1] - self.z_values[i0]) * t) as f32,
        });
        self.slot_to_pt[slot] = id;
        id
    }
}

/// Splits every grid cell along the `field = 0` isoline into CCW `inside` (`field < 0`)
/// and optionally `outside` (`field >= 0`, tagged with `cell_idx`) triangles.
/// Uses flat O(1) slot arrays instead of HashMap for maximum WASM speed.
#[allow(clippy::type_complexity)]
pub(crate) fn marching_squares_split(
    cols: usize,
    rows: usize,
    step_x_mm: f64,
    step_y_mm: f64,
    z_values: &[f64],
    field: &[f64],
    build_outside: bool,
) -> (Vec<Point2D>, Vec<[u32; 3]>, Vec<(usize, [u32; 3])>) {
    let cell_cols = cols - 1;
    let cell_rows = rows - 1;

    let mut cache = PointCache::new(
        cols,
        rows,
        step_x_mm,
        step_y_mm,
        z_values,
        field,
        build_outside,
    );
    let mut inside_tris: Vec<[u32; 3]> = Vec::new();
    let mut outside_tris: Vec<(usize, [u32; 3])> = if build_outside {
        Vec::with_capacity(cell_cols * cell_rows * 2)
    } else {
        Vec::new()
    };

    for r in 0..cell_rows {
        let row0 = r * cols;
        let row1 = (r + 1) * cols;
        for c in 0..cell_cols {
            let in0 = field[row0 + c] < 0.0;
            let in1 = field[row0 + c + 1] < 0.0;
            let in2 = field[row1 + c + 1] < 0.0;
            let in3 = field[row1 + c] < 0.0;

            let mask = (u8::from(in0))
                | (u8::from(in1) << 1)
                | (u8::from(in2) << 2)
                | (u8::from(in3) << 3);

            if mask == 0 && !build_outside {
                continue;
            }

            let cell_idx = r * cell_cols + c;
            let v0 = cache.corner(c, r);
            let v1 = cache.corner(c + 1, r);
            let v2 = cache.corner(c + 1, r + 1);
            let v3 = cache.corner(c, r + 1);

            if mask == 0 {
                outside_tris.push((cell_idx, [v0, v1, v2]));
                outside_tris.push((cell_idx, [v0, v2, v3]));
                continue;
            }
            if mask == 15 {
                inside_tris.push([v0, v1, v2]);
                inside_tris.push([v0, v2, v3]);
                continue;
            }

            let e0 = if in0 != in1 {
                Some(cache.horiz_edge(c, r))
            } else {
                None
            };
            let e1 = if in1 != in2 {
                Some(cache.vert_edge(c + 1, r))
            } else {
                None
            };
            let e2 = if in2 != in3 {
                Some(cache.horiz_edge(c, r + 1))
            } else {
                None
            };
            let e3 = if in3 != in0 {
                Some(cache.vert_edge(c, r))
            } else {
                None
            };

            match mask {
                1 => {
                    let (e0, e3) = (e0.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v0, e0, e3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e0, v1, v2, v3, e3]);
                    }
                }
                2 => {
                    let (e0, e1) = (e0.unwrap(), e1.unwrap());
                    push_in(&mut inside_tris, &[v1, e1, e0]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, e0, e1, v2, v3]);
                    }
                }
                3 => {
                    let (e1, e3) = (e1.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v0, v1, e1, e3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e3, e1, v2, v3]);
                    }
                }
                4 => {
                    let (e1, e2) = (e1.unwrap(), e2.unwrap());
                    push_in(&mut inside_tris, &[v2, e2, e1]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, v1, e1, e2, v3]);
                    }
                }
                5 => {
                    let (e0, e1, e2, e3) = (e0.unwrap(), e1.unwrap(), e2.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v0, e0, e3]);
                    push_in(&mut inside_tris, &[v2, e2, e1]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e0, v1, e1, e2, v3, e3]);
                    }
                }
                6 => {
                    let (e0, e2) = (e0.unwrap(), e2.unwrap());
                    push_in(&mut inside_tris, &[v1, v2, e2, e0]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, e0, e2, v3]);
                    }
                }
                7 => {
                    let (e2, e3) = (e2.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v0, v1, v2, e2, e3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e3, e2, v3]);
                    }
                }
                8 => {
                    let (e2, e3) = (e2.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v3, e3, e2]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, v1, v2, e2, e3]);
                    }
                }
                9 => {
                    let (e0, e2) = (e0.unwrap(), e2.unwrap());
                    push_in(&mut inside_tris, &[v0, e0, e2, v3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e0, v1, v2, e2]);
                    }
                }
                10 => {
                    let (e0, e1, e2, e3) = (e0.unwrap(), e1.unwrap(), e2.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[v1, e1, e0]);
                    push_in(&mut inside_tris, &[v3, e3, e2]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, e0, e1, v2, e2, e3]);
                    }
                }
                11 => {
                    let (e1, e2) = (e1.unwrap(), e2.unwrap());
                    push_in(&mut inside_tris, &[v0, v1, e1, e2, v3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e1, v2, e2]);
                    }
                }
                12 => {
                    let (e1, e3) = (e1.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[e3, e1, v2, v3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, v1, e1, e3]);
                    }
                }
                13 => {
                    let (e0, e1) = (e0.unwrap(), e1.unwrap());
                    push_in(&mut inside_tris, &[v0, e0, e1, v2, v3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[e0, v1, e1]);
                    }
                }
                14 => {
                    let (e0, e3) = (e0.unwrap(), e3.unwrap());
                    push_in(&mut inside_tris, &[e0, v1, v2, v3, e3]);
                    if build_outside {
                        push_out(&mut outside_tris, cell_idx, &[v0, e0, e3]);
                    }
                }
                _ => unreachable!(),
            }
        }
    }

    (cache.points, inside_tris, outside_tris)
}

#[inline]
fn crossing_t(f0: f64, f1: f64) -> f64 {
    if (f1 - f0).abs() > 1e-12 {
        (f0 / (f0 - f1)).clamp(0.02, 0.98)
    } else {
        0.5
    }
}

#[inline]
fn push_in(out: &mut Vec<[u32; 3]>, poly: &[u32]) {
    for i in 1..(poly.len() - 1) {
        out.push([poly[0], poly[i], poly[i + 1]]);
    }
}

#[inline]
fn push_out(out: &mut Vec<(usize, [u32; 3])>, cell_idx: usize, poly: &[u32]) {
    for i in 1..(poly.len() - 1) {
        out.push((cell_idx, [poly[0], poly[i], poly[i + 1]]));
    }
}
