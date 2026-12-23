import assert from "node:assert/strict";
import test from "node:test";
import {
  buildGuestThumbnailPath,
  DEMO_GUEST_STORAGE_KEY,
  loadGuestRoutesFromStorage,
  loadShowcaseStudioConfigs,
  saveGuestRoutesToStorage,
  saveShowcaseStudioConfigs,
  type StorageLike,
} from "./demoGuestStorage.ts";
import {
  GUEST_ROUTE_ID_PREFIX,
  isGuestRouteId,
  isShowcaseRouteId,
  SHOWCASE_ROUTE_ID_PREFIX,
  showcaseItemToRouteSummary,
  showcaseSlugFromId,
  type DemoGuestRoute,
} from "./demoTypes.ts";

class MemoryStorage implements StorageLike {
  readonly data = new Map<string, string>();
  maxBytes: number | null = null;

  getItem(key: string): string | null {
    return this.data.get(key) ?? null;
  }
  setItem(key: string, value: string): void {
    if (this.maxBytes !== null && value.length > this.maxBytes) {
      throw new Error("QuotaExceededError");
    }
    this.data.set(key, value);
  }
  removeItem(key: string): void {
    this.data.delete(key);
  }
}

function makeGuestRoute(idx: number, coordCount = 4): DemoGuestRoute {
  const coords: [number, number][] = Array.from({ length: coordCount }, (_, i) => [
    20.0 + i * 0.002,
    49.2 + i * 0.001,
  ]);
  return {
    id: `${GUEST_ROUTE_ID_PREFIX}route-${idx}`,
    name: `Trasa ${idx}`,
    distance_km: 5.5 + idx,
    ascent_m: 420 + idx * 10,
    waypoints: [coords[0], coords[coords.length - 1]],
    route_coords: coords,
    elevation_profile: [
      { distance_m: 0, elevation_m: 1000 },
      { distance_m: 5500, elevation_m: 1420 },
    ],
    source: idx % 2 === 0 ? "gpx" : "routed",
    track_timestamps: [1700000000, 1700000100],
    studio_config: null,
    thumbnail_path: buildGuestThumbnailPath(coords),
    created_at: `2026-01-0${Math.min(9, idx + 1)}T10:00:00Z`,
  };
}

test("guest route localStorage serialization round-trips and strips timestamps", () => {
  const storage = new MemoryStorage();
  const routes = [makeGuestRoute(1), makeGuestRoute(2)];

  const ok = saveGuestRoutesToStorage(routes, storage);
  assert.equal(ok, true);

  const loaded = loadGuestRoutesFromStorage(storage);
  assert.equal(loaded.length, 2);
  assert.equal(loaded[0].id, `${GUEST_ROUTE_ID_PREFIX}route-1`);
  assert.equal(loaded[0].name, "Trasa 1");
  assert.equal(loaded[0].track_timestamps, null);
  assert.equal(loaded[1].source, "gpx");
  assert.ok(loaded[0].thumbnail_path?.startsWith("M"));
});

test("loadGuestRoutesFromStorage safely ignores corrupt JSON and invalid entries", () => {
  const storage = new MemoryStorage();
  storage.setItem(DEMO_GUEST_STORAGE_KEY, "{not-json");
  assert.deepEqual(loadGuestRoutesFromStorage(storage), []);

  storage.setItem(
    DEMO_GUEST_STORAGE_KEY,
    JSON.stringify({
      version: 1,
      routes: [
        { id: "not-a-guest-id", name: "Bad", route_coords: [[20, 49], [20.1, 49.1]] },
        { id: `${GUEST_ROUTE_ID_PREFIX}short`, name: "Too short", route_coords: [[20, 49]] },
        makeGuestRoute(3),
      ],
    }),
  );
  const loaded = loadGuestRoutesFromStorage(storage);
  assert.equal(loaded.length, 1);
  assert.equal(loaded[0].id, `${GUEST_ROUTE_ID_PREFIX}route-3`);
});

test("saveGuestRoutesToStorage prunes oldest routes when storage quota is tight", () => {
  const storage = new MemoryStorage();
  const routes = [makeGuestRoute(1, 30), makeGuestRoute(2, 30), makeGuestRoute(3, 30)];

  // Fit roughly one route but not all three.
  saveGuestRoutesToStorage([routes[0]], storage);
  const singleSize = (storage.getItem(DEMO_GUEST_STORAGE_KEY) ?? "").length;
  storage.maxBytes = singleSize + 80;

  const savedAll = saveGuestRoutesToStorage(routes, storage);
  assert.equal(savedAll, false);

  const loaded = loadGuestRoutesFromStorage(storage);
  assert.equal(loaded.length, 1);
  assert.equal(loaded[0].id, routes[0].id);
});

test("showcase studio config overrides persist cleanly in storage", () => {
  const storage = new MemoryStorage();
  const key = `${SHOWCASE_ROUTE_ID_PREFIX}morskie-oko-rysy`;
  const saved = saveShowcaseStudioConfigs(
    {
      [key]: {
        mode: "multicolor",
        inlayOptions: { size_mm: 135 },
        colorOptions: { enable_water: true },
        palette: { water: "#2563eb" },
        baseColor: "#e6e1d6",
        insertColor: "#ef4444",
      },
    },
    storage,
  );
  assert.equal(saved, true);

  const loaded = loadShowcaseStudioConfigs(storage);
  assert.equal(loaded[key]?.mode, "multicolor");
  assert.equal(loaded[key]?.inlayOptions.size_mm, 135);
});

test("showcase route ID helpers and summary mapping classify showcase vs guest routes", () => {
  const showcaseId = `${SHOWCASE_ROUTE_ID_PREFIX}morskie-oko-rysy`;
  const guestId = `${GUEST_ROUTE_ID_PREFIX}abc`;

  assert.equal(isShowcaseRouteId(showcaseId), true);
  assert.equal(isShowcaseRouteId(guestId), false);
  assert.equal(isGuestRouteId(guestId), true);
  assert.equal(showcaseSlugFromId(showcaseId), "morskie-oko-rysy");
  assert.equal(showcaseSlugFromId(guestId), null);

  const summary = showcaseItemToRouteSummary({
    id: showcaseId,
    slug: "morskie-oko-rysy",
    name: "Rysy",
    region: "Tatry Wysokie",
    description: "Opis",
    distance_km: 4.65,
    ascent_m: 1245,
    tags: ["Tatry"],
    thumbnail_path: "M5 5L39 39",
  });
  assert.equal(summary.access_role, "viewer");
  assert.equal(summary.owner_display_name, "Tatry Wysokie");
});
