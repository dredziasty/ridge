import {
  computeCropProjection,
  projectGeoPoint,
  unprojectLocalPoint,
} from "../../studio/engine/cropFootprint.ts";
import type {
  DemCropQuery,
  RouteDemData,
  RoutePlace,
  RoutePlacesResponse,
} from "../../studio/model/studioTypes.ts";

const MIN_GRID = 32;
const MAX_GRID = 320;

function clamp(v: number, min: number, max: number): number {
  return v < min ? min : v > max ? max : v;
}

function sampleBilinear(
  elevations: Float32Array,
  cols: number,
  rows: number,
  u: number,
  v: number,
): number {
  const cu = clamp(u, 0, cols - 1);
  const cv = clamp(v, 0, rows - 1);
  const c0 = Math.floor(cu);
  const r0 = Math.floor(cv);
  const c1 = Math.min(c0 + 1, cols - 1);
  const r1 = Math.min(r0 + 1, rows - 1);
  const tx = cu - c0;
  const ty = cv - r0;

  const z00 = elevations[r0 * cols + c0];
  const z10 = elevations[r0 * cols + c1];
  const z01 = elevations[r1 * cols + c0];
  const z11 = elevations[r1 * cols + c1];

  const top = z00 + (z10 - z00) * tx;
  const bottom = z01 + (z11 - z01) * tx;
  return top + (bottom - top) * ty;
}

/**
 * Resamples a pre-sampled static showcase DEM onto any requested Studio crop
 * `(marginPct, rotationDeg, offsetXPct, offsetYPct, squareCrop)` purely in-browser
 * using an exact 2D affine mapping between local metric frames.
 */
export function resampleShowcaseDem(
  baseDem: RouteDemData,
  routeCoords: [number, number][],
  baseCrop: DemCropQuery,
  targetCrop: DemCropQuery,
  targetMaxGrid: number,
): RouteDemData {
  const baseProj = computeCropProjection(routeCoords, baseCrop);
  const targetProj = computeCropProjection(routeCoords, targetCrop);
  if (!baseProj || !targetProj) {
    return baseDem;
  }

  const clampedMaxGrid = clamp(Math.round(targetMaxGrid), MIN_GRID, MAX_GRID);
  const maxSpan = Math.max(targetProj.widthM, targetProj.depthM);
  const cols = clamp(
    Math.round((targetProj.widthM / maxSpan) * (clampedMaxGrid - 1)) + 1,
    MIN_GRID,
    clampedMaxGrid,
  );
  const rows = clamp(
    Math.round((targetProj.depthM / maxSpan) * (clampedMaxGrid - 1)) + 1,
    MIN_GRID,
    clampedMaxGrid,
  );

  // Compute exact 2D affine transform from target local meters (x, y) -> base local meters (bx, by).
  const [lon0, lat0] = unprojectLocalPoint(targetProj, 0, 0);
  const [lonX, latX] = unprojectLocalPoint(targetProj, targetProj.widthM, 0);
  const [lonY, latY] = unprojectLocalPoint(targetProj, 0, targetProj.depthM);

  const [b0x, b0y] = projectGeoPoint(baseProj, lon0, lat0);
  const [bXx, bXy] = projectGeoPoint(baseProj, lonX, latX);
  const [bYx, bYy] = projectGeoPoint(baseProj, lonY, latY);

  const baseMaxU = baseDem.cols - 1;
  const baseMaxV = baseDem.rows - 1;
  const scaleU = baseMaxU / baseProj.widthM;
  const scaleV = baseMaxV / baseProj.depthM;

  const u0 = b0x * scaleU;
  const v0 = b0y * scaleV;
  const duDx = (bXx - b0x) * scaleU;
  const dvDx = (bXy - b0y) * scaleV;
  const duDy = (bYx - b0x) * scaleU;
  const dvDy = (bYy - b0y) * scaleV;

  const elevationsM = new Float32Array(cols * rows);
  const invCols = 1 / (cols - 1);
  const invRows = 1 / (rows - 1);

  for (let r = 0; r < rows; r++) {
    const fy = r * invRows;
    const rowU = u0 + duDy * fy;
    const rowV = v0 + dvDy * fy;
    const rowOffset = r * cols;
    for (let c = 0; c < cols; c++) {
      const fx = c * invCols;
      elevationsM[rowOffset + c] = sampleBilinear(
        baseDem.elevationsM,
        baseDem.cols,
        baseDem.rows,
        rowU + duDx * fx,
        rowV + dvDx * fx,
      );
    }
  }

  let waterMask: Uint8Array | null = null;
  if (baseDem.waterMask) {
    const baseCellCols = baseDem.cols - 1;
    const baseCellRows = baseDem.rows - 1;
    const cellCols = cols - 1;
    const cellRows = rows - 1;
    waterMask = new Uint8Array(cellCols * cellRows);
    const invCellCols = 1 / cellCols;
    const invCellRows = 1 / cellRows;

    for (let r = 0; r < cellRows; r++) {
      const fy = (r + 0.5) * invCellRows;
      const rowU = u0 + duDy * fy;
      const rowV = v0 + dvDy * fy;
      const rowOffset = r * cellCols;
      for (let c = 0; c < cellCols; c++) {
        const fx = (c + 0.5) * invCellCols;
        const bu = Math.floor(rowU + duDx * fx);
        const bv = Math.floor(rowV + dvDx * fx);
        if (bu >= 0 && bu < baseCellCols && bv >= 0 && bv < baseCellRows) {
          waterMask[rowOffset + c] = baseDem.waterMask[bv * baseCellCols + bu];
        }
      }
    }
  }

  const routeXyM = new Float32Array(routeCoords.length * 2);
  for (let i = 0; i < routeCoords.length; i++) {
    const [rx, ry] = projectGeoPoint(
      targetProj,
      routeCoords[i][0],
      routeCoords[i][1],
    );
    routeXyM[i * 2] = rx;
    routeXyM[i * 2 + 1] = ry;
  }

  return {
    cols,
    rows,
    widthM: targetProj.widthM,
    depthM: targetProj.depthM,
    elevationsM,
    routeXyM,
    waterMask,
    demSourceUsed: baseDem.demSourceUsed,
  };
}

/**
 * Reprojects static showcase POIs into the active Studio crop frame and filters
 * out items outside the cropped footprint (matching server `find_route_places`).
 */
export function projectShowcasePlaces(
  basePlaces: RoutePlacesResponse,
  routeCoords: [number, number][],
  targetCrop: DemCropQuery,
  limit = 15,
): RoutePlacesResponse {
  const targetProj = computeCropProjection(routeCoords, targetCrop);
  if (!targetProj) return basePlaces;

  const padX = targetProj.widthM * 0.02;
  const padY = targetProj.depthM * 0.02;
  const projected: RoutePlace[] = [];

  for (const item of basePlaces.items) {
    const [xM, yM] = projectGeoPoint(targetProj, item.lon, item.lat);
    if (
      xM < padX ||
      xM > targetProj.widthM - padX ||
      yM < padY ||
      yM > targetProj.depthM - padY
    ) {
      continue;
    }
    projected.push({
      ...item,
      x_m: Math.round(xM * 10) / 10,
      y_m: Math.round(yM * 10) / 10,
    });
    if (projected.length >= limit) break;
  }

  return {
    items: projected,
    indexed: basePlaces.indexed,
  };
}
