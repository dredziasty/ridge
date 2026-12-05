import type { RouteSummary } from "./routeTypes";

export type RouteSortBy = "created" | "trip_date";
export type RouteSortDir = "desc" | "asc";

export interface RouteSortPreference {
  by: RouteSortBy;
  dir: RouteSortDir;
}

const STORAGE_KEY = "ridge.routes.sort";
const DEFAULT_PREF: RouteSortPreference = { by: "created", dir: "desc" };

function compareAscii(a: string, b: string): number {
  if (a < b) return -1;
  if (a > b) return 1;
  return 0;
}

export function loadRouteSortPreference(): RouteSortPreference {
  if (typeof window === "undefined") return { ...DEFAULT_PREF };
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (!raw) return { ...DEFAULT_PREF };
    const parsed = JSON.parse(raw) as Partial<RouteSortPreference>;
    const by: RouteSortBy = parsed.by === "trip_date" ? "trip_date" : "created";
    const dir: RouteSortDir = parsed.dir === "asc" ? "asc" : "desc";
    return { by, dir };
  } catch {
    return { ...DEFAULT_PREF };
  }
}

export function saveRouteSortPreference(pref: RouteSortPreference): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(pref));
  } catch {
    // Ignore storage quota / privacy mode errors.
  }
}

function compareCreationOrder(a: RouteSummary, b: RouteSummary): number {
  // Route IDs are UUIDv7 (lexicographically ordered by creation timestamp).
  const idCmp = compareAscii(a.id, b.id);
  if (idCmp !== 0) return idCmp;
  return compareAscii(a.created_at, b.created_at);
}

export function sortRoutes(
  routes: readonly RouteSummary[],
  by: RouteSortBy,
  dir: RouteSortDir,
): RouteSummary[] {
  const sign = dir === "asc" ? 1 : -1;
  return [...routes].sort((a, b) => {
    if (by === "trip_date") {
      const aDate = a.trip_date ?? null;
      const bDate = b.trip_date ?? null;
      // Undated routes always stay at the bottom regardless of sort direction.
      if (aDate === null && bDate !== null) return 1;
      if (aDate !== null && bDate === null) return -1;
      if (aDate !== null && bDate !== null) {
        const dateCmp = compareAscii(aDate, bDate);
        if (dateCmp !== 0) return dateCmp * sign;
      }
      return -compareCreationOrder(a, b);
    }

    return compareCreationOrder(a, b) * sign;
  });
}
