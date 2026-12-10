import * as maplibregl from "maplibre-gl";
import { MAP_SEMANTIC_COLORS } from "@/shared/geo/routeColors";
import { buildWaypointGeoJson } from "./syncGeoJson";

export interface MapInteractionCallbacks {
  isDrawing: () => boolean;
  isPinningPhoto: () => boolean;
  canEditWaypoints: () => boolean;
  getWaypoints: () => [number, number][];
  onMoveWaypoint: (index: number, coord: [number, number]) => void;
  onRemoveWaypoint: (index: number) => void;
  onInsertWaypoint: (coord: [number, number]) => void;
  onAddPoint: (coord: [number, number]) => void;
  onCommitPhotoPin: (coord: [number, number]) => void;
  onHoverLngLat: (coord: [number, number]) => void;
  onClearHover: () => void;
  onSelectSavedRoute: (id: string) => void;
}

function buildRoutePopupNode(props: Record<string, unknown>): HTMLDivElement {
  const wrapper = document.createElement("div");
  wrapper.style.cssText =
    `font-family:var(--font-sans,system-ui);font-size:12px;color:${MAP_SEMANTIC_COLORS.ink};background:${MAP_SEMANTIC_COLORS.surface};border:1px solid ${MAP_SEMANTIC_COLORS.line};border-radius:6px;padding:6px 8px;box-shadow:0 12px 32px rgba(0,0,0,0.45);`;

  const title = document.createElement("div");
  title.style.cssText = "font-weight:600;margin-bottom:2px;";
  title.textContent = String(props.name ?? "");

  const printCount = Number(props.print_count);
  const statusBadge =
    printCount > 0
      ? `Wydrukowano${printCount > 1 ? ` ×${printCount}` : ""}`
      : props.planned_for_print === true || props.planned_for_print === "true"
        ? "Do wydruku"
        : "";
  const tagsText =
    typeof props.tags_str === "string" && props.tags_str
      ? ` · ${props.tags_str}`
      : "";

  const meta = document.createElement("div");
  meta.style.cssText = `font-size:11px;color:${MAP_SEMANTIC_COLORS.inkSecondary};font-family:var(--font-mono,monospace);font-variant-numeric:tabular-nums;`;
  meta.textContent = `${Number(props.distance_km).toFixed(2)} km${statusBadge ? ` · ${statusBadge}` : ""}${tagsText}`;

  wrapper.append(title, meta);
  return wrapper;
}

export function attachMapInteractions(
  map: maplibregl.Map,
  cb: MapInteractionCallbacks,
): void {
  let draggingIndex: number | null = null;
  let draggedCoord: [number, number] | null = null;
  let didMoveDrag = false;
  let suppressNextClick = false;
  let hoveringWaypoint = false;

  const handleDragMove = (e: maplibregl.MapMouseEvent) => {
    if (draggingIndex === null) return;
    didMoveDrag = true;
    draggedCoord = [e.lngLat.lng, e.lngLat.lat];
    const previewWps = cb
      .getWaypoints()
      .map((wp, idx) =>
        idx === draggingIndex && draggedCoord ? draggedCoord : wp,
      );
    const wpSrc = map.getSource("route-waypoints") as
      | maplibregl.GeoJSONSource
      | undefined;
    wpSrc?.setData(buildWaypointGeoJson(previewWps));
  };

  const finishDrag = () => {
    if (draggingIndex === null) return;
    const idx = draggingIndex;
    const finalCoord = draggedCoord;
    const moved = didMoveDrag;

    draggingIndex = null;
    draggedCoord = null;
    didMoveDrag = false;
    map.off("mousemove", handleDragMove);
    map.dragPan.enable();
    map.getCanvas().style.cursor = cb.isDrawing()
      ? "crosshair"
      : hoveringWaypoint
        ? "grab"
        : "";

    if (moved && finalCoord) {
      suppressNextClick = true;
      cb.onMoveWaypoint(idx, finalCoord);
    }
  };

  map.on("mouseenter", "route-waypoints-layer", () => {
    hoveringWaypoint = true;
    if (draggingIndex === null && cb.canEditWaypoints()) {
      map.getCanvas().style.cursor = "grab";
    }
  });

  map.on("mouseleave", "route-waypoints-layer", () => {
    hoveringWaypoint = false;
    if (draggingIndex === null) {
      map.getCanvas().style.cursor = cb.isDrawing() ? "crosshair" : "";
    }
  });

  map.on("mousedown", "route-waypoints-layer", (e) => {
    if (e.originalEvent.button !== 0 || !cb.canEditWaypoints()) return;
    const idx = e.features?.[0]?.properties?.index;
    if (typeof idx !== "number") return;
    e.preventDefault();
    draggingIndex = idx;
    draggedCoord = [e.lngLat.lng, e.lngLat.lat];
    didMoveDrag = false;
    map.dragPan.disable();
    map.getCanvas().style.cursor = "grabbing";
    map.on("mousemove", handleDragMove);
    map.once("mouseup", finishDrag);
  });

  map.on("contextmenu", "route-waypoints-layer", (e) => {
    if (!cb.canEditWaypoints()) return;
    const idx = e.features?.[0]?.properties?.index;
    if (typeof idx !== "number") return;
    e.preventDefault();
    cb.onRemoveWaypoint(idx);
  });

  map.on("click", "route-line-layer", (e) => {
    if (!e.originalEvent.shiftKey || !cb.canEditWaypoints()) return;
    suppressNextClick = true;
    cb.onInsertWaypoint([e.lngLat.lng, e.lngLat.lat]);
  });

  map.on("click", (e) => {
    if (suppressNextClick) {
      suppressNextClick = false;
      return;
    }
    if (cb.isPinningPhoto()) {
      cb.onCommitPhotoPin([e.lngLat.lng, e.lngLat.lat]);
      return;
    }
    if (!cb.isDrawing()) return;
    cb.onAddPoint([e.lngLat.lng, e.lngLat.lat]);
  });

  map.on("mousemove", "route-line-layer", (e) => {
    if (cb.isDrawing() || draggingIndex !== null) return;
    cb.onHoverLngLat([e.lngLat.lng, e.lngLat.lat]);
  });

  map.on("mouseleave", "route-line-layer", () => {
    cb.onClearHover();
  });

  const routePopup = new maplibregl.Popup({
    closeButton: false,
    closeOnClick: false,
    offset: 10,
    className: "ridge-map-popup",
  });

  map.on("mouseenter", "all-routes-line", (e) => {
    if (cb.isDrawing()) return;
    map.getCanvas().style.cursor = "pointer";
    const props = e.features?.[0]?.properties as
      | Record<string, unknown>
      | undefined;
    if (!props) return;
    routePopup
      .setLngLat(e.lngLat)
      .setDOMContent(buildRoutePopupNode(props))
      .addTo(map);
  });

  map.on("mousemove", "all-routes-line", (e) => {
    if (cb.isDrawing()) return;
    routePopup.setLngLat(e.lngLat);
  });

  map.on("mouseleave", "all-routes-line", () => {
    routePopup.remove();
    if (draggingIndex === null) {
      map.getCanvas().style.cursor = cb.isDrawing() ? "crosshair" : "";
    }
  });

  map.on("click", "all-routes-line", (e) => {
    if (cb.isDrawing() || cb.isPinningPhoto()) return;
    const id = e.features?.[0]?.properties?.id;
    if (typeof id !== "string" || !id) return;
    suppressNextClick = true;
    routePopup.remove();
    cb.onSelectSavedRoute(id);
  });
}
