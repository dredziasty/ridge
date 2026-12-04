import {
  DEFAULT_INLAY_OPTIONS,
  DEFAULT_LABEL_OPTIONS,
  DEFAULT_PEAK_MARKERS_OPTIONS,
  isMagnetMount,
  resolveMountType,
  type InlayOptions,
  type PeakMarkerGeo,
  type RoutePlace,
} from "./studioTypes";

export interface RouteSummaryInfo {
  name: string | null;
  distanceKm: number;
  ascentM: number | null;
}

export function cloneDefaultInlay(): InlayOptions {
  return {
    ...DEFAULT_INLAY_OPTIONS,
    label: { ...DEFAULT_LABEL_OPTIONS },
    peak_markers: {
      ...DEFAULT_PEAK_MARKERS_OPTIONS,
      points_local_m: [],
      points_geo: [],
    },
  };
}

export function resolveLocalPeakPoints(
  inlayOptions: InlayOptions,
  routePlaces: RoutePlace[],
): [number, number][] {
  if (
    !inlayOptions.peak_markers.enabled ||
    inlayOptions.peak_markers.points_geo.length === 0 ||
    routePlaces.length === 0
  ) {
    return [];
  }
  const byId = new Map(routePlaces.map((p) => [p.id, p]));
  const pts: [number, number][] = [];
  for (const geo of inlayOptions.peak_markers.points_geo) {
    const matched = byId.get(geo.id);
    if (matched) {
      pts.push([matched.x_m, matched.y_m]);
    }
  }
  return pts;
}

export function cloneInlaySnapshot(
  inlayOptions: InlayOptions,
  routePlaces: RoutePlace[],
  includeLocalMarkers = true,
): InlayOptions {
  const mountType = resolveMountType(inlayOptions);
  return {
    size_mm: inlayOptions.size_mm,
    base_mm: inlayOptions.base_mm,
    z_scale: inlayOptions.z_scale,
    margin_pct: inlayOptions.margin_pct,
    insert_width_mm: inlayOptions.insert_width_mm,
    clearance_mm: inlayOptions.clearance_mm,
    protrude_mm: inlayOptions.protrude_mm,
    magnet_enabled: isMagnetMount(mountType),
    mount_type: mountType,
    magnet_diameter_mm: inlayOptions.magnet_diameter_mm,
    magnet_depth_mm: inlayOptions.magnet_depth_mm,
    shape: inlayOptions.shape,
    corner_radius_mm: inlayOptions.corner_radius_mm,
    keychain_hole_enabled: inlayOptions.keychain_hole_enabled,
    keychain_hole_diameter_mm: inlayOptions.keychain_hole_diameter_mm,
    rotation_deg: inlayOptions.rotation_deg,
    offset_x_pct: inlayOptions.offset_x_pct,
    offset_y_pct: inlayOptions.offset_y_pct,
    square_crop: inlayOptions.square_crop,
    label: {
      enabled: inlayOptions.label.enabled,
      title: inlayOptions.label.title,
      subtitle: inlayOptions.label.subtitle,
      placement: inlayOptions.label.placement,
      font_size_mm: inlayOptions.label.font_size_mm,
      depth_mm: inlayOptions.label.depth_mm,
    },
    peak_markers: {
      enabled: inlayOptions.peak_markers.enabled,
      style: inlayOptions.peak_markers.style,
      height_mm: inlayOptions.peak_markers.height_mm,
      size_mm: inlayOptions.peak_markers.size_mm,
      points_local_m: includeLocalMarkers
        ? resolveLocalPeakPoints(inlayOptions, routePlaces)
        : [],
      points_geo: inlayOptions.peak_markers.points_geo.map((p) => ({ ...p })),
    },
  };
}

export function buildRouteSubtitle(route: RouteSummaryInfo): string {
  const parts: string[] = [];
  if (route.distanceKm > 0) {
    parts.push(`${route.distanceKm.toFixed(1)} km`);
  }
  if (route.ascentM !== null) {
    parts.push(`+${Math.round(route.ascentM)} m`);
  }
  return parts.join(" · ");
}

export function pickDefaultPeakMarker(
  routePlaces: RoutePlace[],
): PeakMarkerGeo | null {
  if (routePlaces.length === 0) return null;
  const topPeak =
    routePlaces.find((p) => p.on_route && p.kind === "peak") ??
    routePlaces.find((p) => p.kind === "peak") ??
    routePlaces[0];
  if (!topPeak) return null;
  return {
    id: topPeak.id,
    name: topPeak.name,
    lon: topPeak.lon,
    lat: topPeak.lat,
    elevation_m: topPeak.elevation_m,
  };
}

export function togglePeakMarkerList(
  existing: PeakMarkerGeo[],
  place: RoutePlace,
): PeakMarkerGeo[] {
  const idx = existing.findIndex((p) => p.id === place.id);
  if (idx >= 0) {
    return existing.filter((p) => p.id !== place.id);
  }
  return [
    ...existing,
    {
      id: place.id,
      name: place.name,
      lon: place.lon,
      lat: place.lat,
      elevation_m: place.elevation_m,
    },
  ];
}
