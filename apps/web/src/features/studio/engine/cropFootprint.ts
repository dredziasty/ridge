import type { BaseShape, DemCropQuery, InlayOptions } from "../model/studioTypes";

const METERS_PER_DEG_LAT = 111_319.490_793_273_58;
const MIN_SPAN_M = 200.0;
const MIN_MARGIN_M = 250.0;

export interface LocalCropProjection {
  centerLon: number;
  centerLat: number;
  metersPerDegLon: number;
  cosRot: number;
  sinRot: number;
  originX: number;
  originY: number;
  widthM: number;
  depthM: number;
}

export interface CropFootprintGeometry {
  proj: LocalCropProjection;
  outerBoxRing: [number, number][];
  shapeRing: [number, number][];
  frontEdge: [[number, number], [number, number]];
  bounds: [[number, number], [number, number]];
}

export function projectGeoPoint(
  proj: LocalCropProjection,
  lon: number,
  lat: number,
): [number, number] {
  const gx = (lon - proj.centerLon) * proj.metersPerDegLon;
  const gy = (lat - proj.centerLat) * METERS_PER_DEG_LAT;
  const rx = gx * proj.cosRot + gy * proj.sinRot;
  const ry = -gx * proj.sinRot + gy * proj.cosRot;
  return [rx - proj.originX, ry - proj.originY];
}

/**
 * Projects `peak_markers.points_geo` into `points_local_m` using the exact same
 * crop projection as server-side exports (`project_peak_markers`).
 */
export function attachProjectedPeakMarkers(
  options: InlayOptions,
  routeCoords: [number, number][],
  crop: DemCropQuery,
): InlayOptions {
  if (
    !options.peak_markers.enabled ||
    options.peak_markers.points_geo.length === 0 ||
    routeCoords.length < 2
  ) {
    return options;
  }
  const proj = computeCropProjection(routeCoords, crop);
  if (!proj) return options;
  return {
    ...options,
    peak_markers: {
      ...options.peak_markers,
      points_local_m: options.peak_markers.points_geo.map((geo) =>
        projectGeoPoint(proj, geo.lon, geo.lat),
      ),
    },
  };
}

export function unprojectLocalPoint(
  proj: LocalCropProjection,
  xLocal: number,
  yLocal: number,
): [number, number] {
  const rx = proj.originX + xLocal;
  const ry = proj.originY + yLocal;
  const gx = rx * proj.cosRot - ry * proj.sinRot;
  const gy = rx * proj.sinRot + ry * proj.cosRot;
  return [
    proj.centerLon + gx / proj.metersPerDegLon,
    proj.centerLat + gy / METERS_PER_DEG_LAT,
  ];
}

/**
 * Mirrors `build_local_projection` in `apps/server/src/routes/stl/dem.rs`
 * so the 2D crop preview in 3D Studio matches the generated DEM / STL / 3MF
 * cutout geometry at 60 fps without round-tripping to the backend.
 */
export function computeCropProjection(
  coords: [number, number][],
  crop: DemCropQuery,
): LocalCropProjection | null {
  if (coords.length < 2) return null;

  let minLon = Number.POSITIVE_INFINITY;
  let maxLon = Number.NEGATIVE_INFINITY;
  let minLat = Number.POSITIVE_INFINITY;
  let maxLat = Number.NEGATIVE_INFINITY;

  for (const [lon, lat] of coords) {
    if (!Number.isFinite(lon) || !Number.isFinite(lat)) continue;
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  }

  if (!Number.isFinite(minLon)) return null;

  const centerLon = 0.5 * (minLon + maxLon);
  const centerLat = 0.5 * (minLat + maxLat);
  const metersPerDegLon =
    METERS_PER_DEG_LAT * Math.max(Math.cos((centerLat * Math.PI) / 180), 1e-6);

  const theta = (crop.rotationDeg * Math.PI) / 180;
  const cosRot = Math.cos(theta);
  const sinRot = Math.sin(theta);

  let minX = Number.POSITIVE_INFINITY;
  let maxX = Number.NEGATIVE_INFINITY;
  let minY = Number.POSITIVE_INFINITY;
  let maxY = Number.NEGATIVE_INFINITY;

  for (const [lon, lat] of coords) {
    const gx = (lon - centerLon) * metersPerDegLon;
    const gy = (lat - centerLat) * METERS_PER_DEG_LAT;
    const rx = gx * cosRot + gy * sinRot;
    const ry = -gx * sinRot + gy * cosRot;
    if (rx < minX) minX = rx;
    if (rx > maxX) maxX = rx;
    if (ry < minY) minY = ry;
    if (ry > maxY) maxY = ry;
  }

  const rawSpanX = Math.max(maxX - minX, MIN_SPAN_M);
  const rawSpanY = Math.max(maxY - minY, MIN_SPAN_M);
  const [spanX, spanY] = crop.squareCrop
    ? [Math.max(rawSpanX, rawSpanY), Math.max(rawSpanX, rawSpanY)]
    : [rawSpanX, rawSpanY];

  const marginM = Math.max(
    Math.max(spanX, spanY) * (crop.marginPct / 100),
    MIN_MARGIN_M,
  );

  const widthM = spanX + 2 * marginM;
  const depthM = spanY + 2 * marginM;
  const shiftX = (crop.offsetXPct / 100) * widthM;
  const shiftY = (crop.offsetYPct / 100) * depthM;

  const originX = 0.5 * (minX + maxX) - 0.5 * spanX - marginM + shiftX;
  const originY = 0.5 * (minY + maxY) - 0.5 * spanY - marginM + shiftY;

  return {
    centerLon,
    centerLat,
    metersPerDegLon,
    cosRot,
    sinRot,
    originX,
    originY,
    widthM,
    depthM,
  };
}

function buildLocalShapeRing(
  widthM: number,
  depthM: number,
  shape: BaseShape,
  cornerRadiusMm: number,
  sizeMm: number,
): [number, number][] {
  const cx = widthM * 0.5;
  const cy = depthM * 0.5;

  if (shape === "circle") {
    const r = Math.min(cx, cy);
    const segments = 56;
    const pts: [number, number][] = [];
    for (let i = 0; i <= segments; i++) {
      const a = (i / segments) * Math.PI * 2;
      pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
    }
    return pts;
  }

  if (shape === "hexagon") {
    // Flat-top hexagon matching `crates/ridge-stl/src/inlay/shape.rs`
    const r = Math.min(cx, cy);
    const pts: [number, number][] = [];
    for (let i = 0; i <= 6; i++) {
      const a = (i * Math.PI) / 3;
      pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
    }
    return pts;
  }

  if (shape === "rounded_rect") {
    const metersPerMm = Math.max(widthM, depthM) / Math.max(sizeMm, 1);
    const r = Math.max(
      1,
      Math.min(cornerRadiusMm * metersPerMm, cx * 0.9, cy * 0.9),
    );
    const arcSteps = 8;
    const corners: Array<{ cx: number; cy: number; start: number; end: number }> =
      [
        { cx: widthM - r, cy: r, start: -Math.PI / 2, end: 0 },
        { cx: widthM - r, cy: depthM - r, start: 0, end: Math.PI / 2 },
        { cx: r, cy: depthM - r, start: Math.PI / 2, end: Math.PI },
        { cx: r, cy: r, start: Math.PI, end: (3 * Math.PI) / 2 },
      ];
    const pts: [number, number][] = [];
    for (const c of corners) {
      for (let i = 0; i <= arcSteps; i++) {
        const a = c.start + ((c.end - c.start) * i) / arcSteps;
        pts.push([c.cx + Math.cos(a) * r, c.cy + Math.sin(a) * r]);
      }
    }
    pts.push(pts[0]);
    return pts;
  }

  return [
    [0, 0],
    [widthM, 0],
    [widthM, depthM],
    [0, depthM],
    [0, 0],
  ];
}

export function buildCropFootprint(
  coords: [number, number][],
  crop: DemCropQuery,
  shape: BaseShape,
  cornerRadiusMm: number,
  sizeMm: number,
): CropFootprintGeometry | null {
  const effectiveSquare =
    crop.squareCrop || shape === "circle" || shape === "hexagon";
  const proj = computeCropProjection(coords, {
    ...crop,
    squareCrop: effectiveSquare,
  });
  if (!proj) return null;

  const outerLocal: [number, number][] = [
    [0, 0],
    [proj.widthM, 0],
    [proj.widthM, proj.depthM],
    [0, proj.depthM],
    [0, 0],
  ];
  const outerBoxRing = outerLocal.map(([x, y]) => unprojectLocalPoint(proj, x, y));

  const shapeLocal = buildLocalShapeRing(
    proj.widthM,
    proj.depthM,
    shape,
    cornerRadiusMm,
    sizeMm,
  );
  const shapeRing = shapeLocal.map(([x, y]) => unprojectLocalPoint(proj, x, y));

  const frontEdge: [[number, number], [number, number]] = [
    unprojectLocalPoint(proj, proj.widthM * 0.18, 0),
    unprojectLocalPoint(proj, proj.widthM * 0.82, 0),
  ];

  let minLon = Number.POSITIVE_INFINITY;
  let maxLon = Number.NEGATIVE_INFINITY;
  let minLat = Number.POSITIVE_INFINITY;
  let maxLat = Number.NEGATIVE_INFINITY;
  for (const [lon, lat] of outerBoxRing) {
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  }

  return {
    proj,
    outerBoxRing,
    shapeRing,
    frontEdge,
    bounds: [
      [minLon, minLat],
      [maxLon, maxLat],
    ],
  };
}
