export const COARSE_DIM = 8;
export const SUB_DIM = 4;
export const FINE_DIM = COARSE_DIM * SUB_DIM; // 32 x 32 = 1024 fine cells
export const FINE_COUNT = FINE_DIM * FINE_DIM;
export const COARSE_COUNT = COARSE_DIM * COARSE_DIM;

export interface SpatialGridData {
  triangleCount: number;
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
  cellOffsets: Uint32Array;
  cellTriIndices: Uint32Array;
  fineMinZ: Float32Array;
  fineMaxZ: Float32Array;
  coarseMinZ: Float32Array;
  coarseMaxZ: Float32Array;
  coarseHasTris: Uint8Array;
}

/**
 * Builds a two-level (8x8 -> 32x32) flat CSR spatial grid over a flat triangle
 * position buffer (`[x0,y0,z0, x1,y1,z1, x2,y2,z2, ...]`) with zero per-triangle GC objects.
 */
export function buildSpatialGrid(positions: Float32Array): SpatialGridData {
  const triCount = Math.floor(positions.length / 9);
  const cellOffsets = new Uint32Array(FINE_COUNT + 1);
  const fineMinZ = new Float32Array(FINE_COUNT);
  const fineMaxZ = new Float32Array(FINE_COUNT);
  const coarseMinZ = new Float32Array(COARSE_COUNT);
  const coarseMaxZ = new Float32Array(COARSE_COUNT);
  const coarseHasTris = new Uint8Array(COARSE_COUNT);

  fineMinZ.fill(Number.POSITIVE_INFINITY);
  fineMaxZ.fill(Number.NEGATIVE_INFINITY);
  coarseMinZ.fill(Number.POSITIVE_INFINITY);
  coarseMaxZ.fill(Number.NEGATIVE_INFINITY);

  if (triCount === 0) {
    return {
      triangleCount: 0,
      minX: 0,
      minY: 0,
      maxX: 0,
      maxY: 0,
      cellOffsets,
      cellTriIndices: new Uint32Array(0),
      fineMinZ,
      fineMaxZ,
      coarseMinZ,
      coarseMaxZ,
      coarseHasTris,
    };
  }

  let rawMinX = Number.POSITIVE_INFINITY;
  let rawMaxX = Number.NEGATIVE_INFINITY;
  let rawMinY = Number.POSITIVE_INFINITY;
  let rawMaxY = Number.NEGATIVE_INFINITY;

  for (let i = 0; i < positions.length; i += 3) {
    const x = positions[i];
    const y = positions[i + 1];
    if (x < rawMinX) rawMinX = x;
    if (x > rawMaxX) rawMaxX = x;
    if (y < rawMinY) rawMinY = y;
    if (y > rawMaxY) rawMaxY = y;
  }

  // Pad slightly so boundary vertices stay strictly inside [0, FINE_DIM - 1]
  const minX = rawMinX - 1e-3;
  const maxX = rawMaxX + 1e-3;
  const minY = rawMinY - 1e-3;
  const maxY = rawMaxY + 1e-3;
  const invX = FINE_DIM / Math.max(1e-4, maxX - minX);
  const invY = FINE_DIM / Math.max(1e-4, maxY - minY);

  const counts = new Uint32Array(FINE_COUNT);

  // Pass 1: count triangle-cell overlaps and compute per-cell Z bounds
  for (let t = 0; t < triCount; t++) {
    const base = t * 9;
    const x0 = positions[base];
    const y0 = positions[base + 1];
    const z0 = positions[base + 2];
    const x1 = positions[base + 3];
    const y1 = positions[base + 4];
    const z1 = positions[base + 5];
    const x2 = positions[base + 6];
    const y2 = positions[base + 7];
    const z2 = positions[base + 8];

    const tMinX = x0 < x1 ? (x0 < x2 ? x0 : x2) : x1 < x2 ? x1 : x2;
    const tMaxX = x0 > x1 ? (x0 > x2 ? x0 : x2) : x1 > x2 ? x1 : x2;
    const tMinY = y0 < y1 ? (y0 < y2 ? y0 : y2) : y1 < y2 ? y1 : y2;
    const tMaxY = y0 > y1 ? (y0 > y2 ? y0 : y2) : y1 > y2 ? y1 : y2;
    const tMinZ = z0 < z1 ? (z0 < z2 ? z0 : z2) : z1 < z2 ? z1 : z2;
    const tMaxZ = z0 > z1 ? (z0 > z2 ? z0 : z2) : z1 > z2 ? z1 : z2;

    const c0 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMinX - minX) * invX)));
    const c1 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMaxX - minX) * invX)));
    const r0 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMinY - minY) * invY)));
    const r1 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMaxY - minY) * invY)));

    for (let r = r0; r <= r1; r++) {
      const rowOff = r * FINE_DIM;
      for (let c = c0; c <= c1; c++) {
        const idx = rowOff + c;
        counts[idx]++;
        if (tMinZ < fineMinZ[idx]) fineMinZ[idx] = tMinZ;
        if (tMaxZ > fineMaxZ[idx]) fineMaxZ[idx] = tMaxZ;
      }
    }
  }

  // Prefix sum offsets + aggregate coarse 8x8 Z bounds
  let totalRefs = 0;
  for (let i = 0; i < FINE_COUNT; i++) {
    cellOffsets[i] = totalRefs;
    totalRefs += counts[i];
    if (counts[i] > 0) {
      const fr = Math.floor(i / FINE_DIM);
      const fc = i - fr * FINE_DIM;
      const ci = Math.floor(fr / SUB_DIM) * COARSE_DIM + Math.floor(fc / SUB_DIM);
      coarseHasTris[ci] = 1;
      if (fineMinZ[i] < coarseMinZ[ci]) coarseMinZ[ci] = fineMinZ[i];
      if (fineMaxZ[i] > coarseMaxZ[ci]) coarseMaxZ[ci] = fineMaxZ[i];
    }
  }
  cellOffsets[FINE_COUNT] = totalRefs;

  // Pass 2: populate flat CSR triangle index array
  const cursor = new Uint32Array(cellOffsets.subarray(0, FINE_COUNT));
  const cellTriIndices = new Uint32Array(totalRefs);

  for (let t = 0; t < triCount; t++) {
    const base = t * 9;
    const x0 = positions[base];
    const y0 = positions[base + 1];
    const x1 = positions[base + 3];
    const y1 = positions[base + 4];
    const x2 = positions[base + 6];
    const y2 = positions[base + 7];

    const tMinX = x0 < x1 ? (x0 < x2 ? x0 : x2) : x1 < x2 ? x1 : x2;
    const tMaxX = x0 > x1 ? (x0 > x2 ? x0 : x2) : x1 > x2 ? x1 : x2;
    const tMinY = y0 < y1 ? (y0 < y2 ? y0 : y2) : y1 < y2 ? y1 : y2;
    const tMaxY = y0 > y1 ? (y0 > y2 ? y0 : y2) : y1 > y2 ? y1 : y2;

    const c0 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMinX - minX) * invX)));
    const c1 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMaxX - minX) * invX)));
    const r0 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMinY - minY) * invY)));
    const r1 = Math.max(0, Math.min(FINE_DIM - 1, Math.floor((tMaxY - minY) * invY)));

    for (let r = r0; r <= r1; r++) {
      const rowOff = r * FINE_DIM;
      for (let c = c0; c <= c1; c++) {
        const idx = rowOff + c;
        cellTriIndices[cursor[idx]++] = t;
      }
    }
  }

  return {
    triangleCount: triCount,
    minX,
    minY,
    maxX,
    maxY,
    cellOffsets,
    cellTriIndices,
    fineMinZ,
    fineMaxZ,
    coarseMinZ,
    coarseMaxZ,
    coarseHasTris,
  };
}
