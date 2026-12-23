import type {
  DemCropQuery,
  DemSourceMode,
  InlayOptions,
  RouteDemData,
} from "./studioTypes";

export const MIN_EXPORT_GRID_POINTS = 32;
/** Matches `MAX_PREVIEW_GRID_POINTS` in `apps/server/src/routes/stl/dem.rs`. */
export const MAX_EXPORT_GRID_POINTS = 320;
export const DEFAULT_EXPORT_CELL_SIZE_MM = 0.35;

export type StudioExportKind =
  | "base-stl"
  | "insert-stl"
  | "base-3mf"
  | "bundle-zip"
  | "tolerance-test";

const POLISH_ASCII_MAP: Record<string, string> = {
  ą: "a",
  Ą: "a",
  ć: "c",
  Ć: "c",
  ę: "e",
  Ę: "e",
  ł: "l",
  Ł: "l",
  ń: "n",
  Ń: "n",
  ó: "o",
  Ó: "o",
  ś: "s",
  Ś: "s",
  ź: "z",
  Ź: "z",
  ż: "z",
  Ż: "z",
};

/**
 * Mirrors `ridge_stl::sanitize_filename` so client-side download filenames match
 * server `Content-Disposition` headers and internal ZIP entry names verbatim.
 */
export function sanitizeExportSlug(name: string | null | undefined): string {
  if (!name) return "ridge-route";

  let out = "";
  let prevDash = false;

  for (const ch of name) {
    let mapped: string | null = POLISH_ASCII_MAP[ch] ?? null;
    if (mapped === null && /^[A-Za-z0-9]$/.test(ch)) {
      mapped = ch.toLowerCase();
    }

    if (mapped !== null) {
      out += mapped;
      prevDash = false;
    } else if (!prevDash && out.length > 0) {
      out += "-";
      prevDash = true;
    }
  }

  const trimmed = out.replace(/^-+|-+$/g, "");
  return trimmed.length === 0 ? "ridge-route" : trimmed.slice(0, 64);
}

export function buildExportFilename(
  kind: StudioExportKind,
  routeName?: string | null,
): string {
  if (kind === "tolerance-test") {
    return "ridge-test-pasowania-25x25.stl";
  }
  const slug = sanitizeExportSlug(routeName);
  switch (kind) {
    case "base-stl":
      return `${slug}-mapa.stl`;
    case "insert-stl":
      return `${slug}-trasa.stl`;
    case "base-3mf":
      return `${slug}-mapa.3mf`;
    case "bundle-zip":
      return `${slug}-ridge.zip`;
  }
}

export function exportMimeType(kind: StudioExportKind): string {
  switch (kind) {
    case "base-stl":
    case "insert-stl":
    case "tolerance-test":
      return "model/stl";
    case "base-3mf":
      return "model/3mf";
    case "bundle-zip":
      return "application/zip";
  }
}

/**
 * Computes the export DEM grid resolution matching the server's
 * `(size_mm / cell_size_mm).round() + 1` formula, clamped to the WASM/DEM ceiling (`320`).
 */
export function computeExportMaxGrid(
  sizeMm: number,
  cellSizeMm = DEFAULT_EXPORT_CELL_SIZE_MM,
): number {
  if (
    !Number.isFinite(sizeMm) ||
    !Number.isFinite(cellSizeMm) ||
    sizeMm <= 0 ||
    cellSizeMm <= 0
  ) {
    return MAX_EXPORT_GRID_POINTS;
  }
  const target = Math.round(sizeMm / cellSizeMm) + 1;
  return Math.max(
    MIN_EXPORT_GRID_POINTS,
    Math.min(MAX_EXPORT_GRID_POINTS, target),
  );
}

export function buildCropFromInlayOptions(
  options: Pick<
    InlayOptions,
    | "margin_pct"
    | "rotation_deg"
    | "offset_x_pct"
    | "offset_y_pct"
    | "square_crop"
    | "shape"
  >,
): DemCropQuery {
  return {
    marginPct: options.margin_pct,
    rotationDeg: options.rotation_deg,
    offsetXPct: options.offset_x_pct,
    offsetYPct: options.offset_y_pct,
    squareCrop:
      options.square_crop ||
      options.shape === "circle" ||
      options.shape === "hexagon",
  };
}

export function buildDemCacheKey(
  routeId: string,
  crop: DemCropQuery,
  demSource: DemSourceMode = "auto",
): string {
  return `${routeId}|${crop.marginPct}|${crop.rotationDeg}|${crop.offsetXPct}|${crop.offsetYPct}|${crop.squareCrop}|${demSource}`;
}

export function isDemSufficientForExport(
  dem: Pick<RouteDemData, "cols" | "rows">,
  requiredMaxGrid: number,
): boolean {
  return Math.max(dem.cols, dem.rows) >= requiredMaxGrid;
}
