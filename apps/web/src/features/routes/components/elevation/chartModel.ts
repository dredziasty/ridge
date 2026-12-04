import {
  sampleElevationAtDistance,
  type ElevationSample,
} from "@/shared/geo/elevation";
import type { RouteProfilePlace } from "@/features/map/api/placesApi";

export const CHART_HEIGHT = 122;
export const PAD_LEFT = 42;
export const PAD_RIGHT = 14;
export const PAD_TOP = 26;
export const PAD_BOTTOM = 22;
export const PLOT_H = CHART_HEIGHT - PAD_TOP - PAD_BOTTOM;

export interface ChartGeometry {
  totalDistM: number;
  yMin: number;
  ySpan: number;
  linePath: string;
  areaPath: string;
  yTicks: { y: number; label: string }[];
  xTicks: { x: number; label: string; align: string }[];
}

export interface PlottedPoi {
  poi: RouteProfilePlace;
  profileDistM: number;
  x: number;
  y: number;
  showLabel: boolean;
  shortLabel: string;
}

export function buildChartGeometry(
  profile: ElevationSample[] | null,
  plotW: number,
): ChartGeometry | null {
  if (!profile || profile.length < 2) return null;

  const totalDistM = Math.max(1, profile[profile.length - 1].distance_m);
  let minE = profile[0].elevation_m;
  let maxE = profile[0].elevation_m;
  for (let i = 1; i < profile.length; i++) {
    const e = profile[i].elevation_m;
    if (e < minE) minE = e;
    if (e > maxE) maxE = e;
  }

  const rawSpan = Math.max(20, maxE - minE);
  const padE = rawSpan * 0.1;
  const yMin = Math.floor((minE - padE) / 10) * 10;
  const yMax = Math.ceil((maxE + padE) / 10) * 10;
  const ySpan = Math.max(20, yMax - yMin);

  const maxPts = 320;
  const step = profile.length > maxPts ? (profile.length - 1) / (maxPts - 1) : 1;
  const pts: { x: number; y: number }[] = [];

  if (step === 1) {
    for (const s of profile) {
      const x = PAD_LEFT + (s.distance_m / totalDistM) * plotW;
      const y = PAD_TOP + (1 - (s.elevation_m - yMin) / ySpan) * PLOT_H;
      pts.push({ x, y });
    }
  } else {
    for (let i = 0; i < maxPts; i++) {
      const idx = Math.min(profile.length - 1, Math.round(i * step));
      const s = profile[idx];
      const x = PAD_LEFT + (s.distance_m / totalDistM) * plotW;
      const y = PAD_TOP + (1 - (s.elevation_m - yMin) / ySpan) * PLOT_H;
      pts.push({ x, y });
    }
  }

  const linePath = pts
    .map((p, i) => `${i === 0 ? "M" : "L"}${p.x.toFixed(1)},${p.y.toFixed(1)}`)
    .join(" ");

  const baselineY = (PAD_TOP + PLOT_H).toFixed(1);
  const areaPath = `${linePath} L${pts[pts.length - 1].x.toFixed(1)},${baselineY} L${pts[0].x.toFixed(1)},${baselineY} Z`;

  const yTicks = [0, 0.5, 1].map((frac) => {
    const val = yMin + frac * ySpan;
    const y = PAD_TOP + (1 - frac) * PLOT_H;
    return { y, label: `${Math.round(val)}` };
  });

  const xTickCount = plotW < 280 ? 3 : plotW < 520 ? 5 : 7;
  const xTicks = Array.from({ length: xTickCount }, (_, i) => {
    const frac = i / (xTickCount - 1);
    const km = (totalDistM * frac) / 1000;
    const x = PAD_LEFT + frac * plotW;
    const label =
      totalDistM < 5000 ? `${km.toFixed(1)} km` : `${Math.round(km)} km`;
    return {
      x,
      label,
      align: i === 0 ? "start" : i === xTickCount - 1 ? "end" : "middle",
    };
  });

  return { totalDistM, yMin, ySpan, linePath, areaPath, yTicks, xTicks };
}

export function buildPlottedPois(
  geo: ChartGeometry | null,
  profile: ElevationSample[] | null,
  pois: RouteProfilePlace[],
  totalCoordsM: number,
  plotW: number,
): PlottedPoi[] {
  if (!geo || !profile || profile.length < 2 || pois.length === 0) return [];

  const scale = totalCoordsM > 0 ? geo.totalDistM / totalCoordsM : 1;
  const raw = pois.map((poi) => {
    const profileDistM = Math.max(
      0,
      Math.min(geo.totalDistM, poi.route_distance_m * scale),
    );
    const elevM = sampleElevationAtDistance(profile, profileDistM);
    const x = PAD_LEFT + (profileDistM / geo.totalDistM) * plotW;
    const y = PAD_TOP + (1 - (elevM - geo.yMin) / geo.ySpan) * PLOT_H;
    const trimmedName =
      poi.name.length > 16 ? `${poi.name.slice(0, 15)}…` : poi.name;
    const shortLabel =
      poi.elevation_m !== null ? `${trimmedName} ${poi.elevation_m}m` : trimmedName;
    return { poi, profileDistM, x, y, showLabel: false, shortLabel };
  });

  const maxLabels = plotW < 340 ? 2 : plotW < 560 ? 3 : 5;
  const minGapPx = 92;
  const byPriority = [...raw].sort(
    (a, b) => a.poi.priority_rank - b.poi.priority_rank,
  );
  const placedXs: number[] = [];
  for (const item of byPriority) {
    if (placedXs.length >= maxLabels) break;
    if (item.x < PAD_LEFT + 34 || item.x > PAD_LEFT + plotW - 34) continue;
    if (placedXs.every((px) => Math.abs(px - item.x) >= minGapPx)) {
      item.showLabel = true;
      placedXs.push(item.x);
    }
  }
  return raw;
}

export function poiColor(kind: string): string {
  if (kind === "hut") return "#38bdf8";
  if (kind === "saddle") return "#a78bfa";
  return "#f59e0b";
}

export function poiKindLabel(kind: string): string {
  if (kind === "hut") return "Schronisko";
  if (kind === "saddle") return "Przełęcz";
  if (kind === "peak") return "Szczyt";
  return "Punkt";
}

export function gradeColorClass(gradePct: number): string {
  if (gradePct >= 12) return "text-danger";
  if (gradePct >= 6) return "text-accent";
  if (gradePct <= -12) return "text-sky-400";
  return "text-ink-secondary";
}

export function findActiveHoveredPoi(
  plottedPois: PlottedPoi[],
  hoveredPoiId: string | null,
  hoverX: number | null,
): PlottedPoi | null {
  if (plottedPois.length === 0) return null;
  if (hoveredPoiId) {
    const direct = plottedPois.find((p) => p.poi.id === hoveredPoiId);
    if (direct) return direct;
  }
  if (hoverX === null) return null;
  let nearest: PlottedPoi | null = null;
  let bestPx = 14;
  for (const item of plottedPois) {
    const dx = Math.abs(item.x - hoverX);
    if (dx < bestPx) {
      bestPx = dx;
      nearest = item;
    }
  }
  return nearest;
}
