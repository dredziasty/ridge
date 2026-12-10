export const DEFAULT_PLANNING_ROUTE_COLOR = "#ec4899";
export const DEFAULT_DISPLAY_ROUTE_COLOR = "#f97316";

/** Curated cartographic route palette shared identically with Ridge Mobile. */
export const ROUTE_COLORS = [
  { label: "Pomarańcz szlakowy", value: "#f97316" },
  { label: "Magenta", value: "#ec4899" },
  { label: "Błękit lodowcowy", value: "#0ea5e9" },
  { label: "Fiolet graniowy", value: "#a855f7" },
  { label: "Morski turkus", value: "#14b8a6" },
  { label: "Karmazyn", value: "#ef4444" },
  { label: "Bursztyn", value: "#f59e0b" },
] as const;

export type RouteColor = (typeof ROUTE_COLORS)[number]["value"];

/** Canonical Ridge Alpine Slate hex tokens for MapLibre GL and inline DOM popups. */
export const MAP_SEMANTIC_COLORS = {
  accent: "#f97316",
  success: "#22c55e",
  warning: "#f59e0b",
  info: "#38bdf8",
  danger: "#ef4444",
  canvas: "#0d1014",
  surface: "#151921",
  ink: "#f3f5f8",
  inkSecondary: "#b4bcc8",
  inkMuted: "#7c8594",
  line: "rgba(255, 255, 255, 0.14)",
  white: "#ffffff",
} as const;

const HEX_COLOR_RE = /^#[0-9a-fA-F]{6}$/;

export function sanitizeHexColor(
  raw: string | null | undefined,
  fallback: string,
): string {
  if (!raw) return fallback;
  const trimmed = raw.trim();
  return HEX_COLOR_RE.test(trimmed) ? trimmed.toLowerCase() : fallback;
}

/** Unified POI marker color shared between Web and Mobile (Peak=warning, Saddle=success, Hut=info). */
export function poiSemanticColor(kind: string): string {
  if (kind === "hut") return MAP_SEMANTIC_COLORS.info;
  if (kind === "saddle") return MAP_SEMANTIC_COLORS.success;
  return MAP_SEMANTIC_COLORS.warning;
}
