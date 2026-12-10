import * as maplibregl from "maplibre-gl";
import { MAP_SEMANTIC_COLORS } from "@/shared/geo/routeColors";
import { formatPhotoDateTime } from "@/features/photos/model/photoTypes";

export interface PhotoInteractionCallbacks {
  isDrawing: () => boolean;
  isPinningPhoto: () => boolean;
  onHoverPhoto: (photoId: string | null) => void;
  onSelectPhoto: (photoId: string) => void;
}

function buildPhotoPopupNode(props: Record<string, unknown>): HTMLDivElement {
  const wrapper = document.createElement("div");
  wrapper.style.cssText =
    `width:168px;font-family:var(--font-sans,system-ui);font-size:11px;color:${MAP_SEMANTIC_COLORS.ink};background:${MAP_SEMANTIC_COLORS.surface};border:1px solid ${MAP_SEMANTIC_COLORS.line};border-radius:8px;overflow:hidden;box-shadow:0 12px 32px rgba(0,0,0,0.45);`;

  const status = typeof props.status === "string" ? props.status : "ready";
  const thumbUrl = typeof props.thumb_url === "string" ? props.thumb_url : "";
  if (status === "ready" && thumbUrl) {
    const img = document.createElement("img");
    img.src = thumbUrl;
    img.alt = String(props.filename || "Zdjęcie");
    img.style.cssText =
      `display:block;width:100%;height:112px;object-fit:cover;background:${MAP_SEMANTIC_COLORS.canvas};`;
    wrapper.appendChild(img);
  } else {
    const placeholder = document.createElement("div");
    placeholder.style.cssText =
      `display:flex;align-items:center;justify-content:center;width:100%;height:68px;background:${MAP_SEMANTIC_COLORS.canvas};color:${MAP_SEMANTIC_COLORS.inkSecondary};font-size:11px;`;
    placeholder.textContent =
      status === "failed" ? "Błąd przetwarzania" : "Przetwarzanie miniatury…";
    wrapper.appendChild(placeholder);
  }

  const takenAtRaw =
    typeof props.taken_at === "string" && props.taken_at ? props.taken_at : null;
  const takenLabel = formatPhotoDateTime(takenAtRaw);

  if (takenLabel) {
    const body = document.createElement("div");
    body.style.cssText = "padding:6px 8px;";
    const timeEl = document.createElement("div");
    timeEl.style.cssText =
      `font-size:10px;color:${MAP_SEMANTIC_COLORS.inkSecondary};font-family:var(--font-mono,monospace);font-variant-numeric:tabular-nums;`;
    timeEl.textContent = takenLabel;
    body.appendChild(timeEl);
    wrapper.appendChild(body);
  }

  return wrapper;
}

function buildClusterPopupNode(count: number): HTMLDivElement {
  const wrapper = document.createElement("div");
  wrapper.style.cssText =
    `font-family:var(--font-sans,system-ui);font-size:11px;color:${MAP_SEMANTIC_COLORS.ink};background:${MAP_SEMANTIC_COLORS.surface};border:1px solid ${MAP_SEMANTIC_COLORS.line};border-radius:6px;padding:5px 8px;box-shadow:0 12px 32px rgba(0,0,0,0.45);`;
  wrapper.textContent = `${count} zdjęć — kliknij, aby przybliżyć`;
  return wrapper;
}

export function attachPhotoInteractions(
  map: maplibregl.Map,
  cb: PhotoInteractionCallbacks,
): void {
  const popup = new maplibregl.Popup({
    closeButton: false,
    closeOnClick: false,
    offset: 22,
    className: "ridge-map-popup",
  });

  map.on("mouseenter", "route-photos-pins", (e) => {
    if (cb.isDrawing() || cb.isPinningPhoto()) return;
    map.getCanvas().style.cursor = "pointer";
    const feat = e.features?.[0];
    const props = feat?.properties as Record<string, unknown> | undefined;
    const id = typeof props?.id === "string" ? props.id : null;
    if (!props || !id) return;

    cb.onHoverPhoto(id);
    const coords =
      feat?.geometry.type === "Point"
        ? (feat.geometry.coordinates as [number, number])
        : ([e.lngLat.lng, e.lngLat.lat] as [number, number]);
    popup.setLngLat(coords).setDOMContent(buildPhotoPopupNode(props)).addTo(map);
  });

  map.on("mouseleave", "route-photos-pins", () => {
    popup.remove();
    cb.onHoverPhoto(null);
    map.getCanvas().style.cursor =
      cb.isDrawing() || cb.isPinningPhoto() ? "crosshair" : "";
  });

  map.on("click", "route-photos-pins", (e) => {
    if (cb.isDrawing() || cb.isPinningPhoto()) return;
    const id = e.features?.[0]?.properties?.id;
    if (typeof id !== "string" || !id) return;
    popup.remove();
    cb.onSelectPhoto(id);
  });

  map.on("mouseenter", "route-photos-clusters", (e) => {
    if (cb.isDrawing() || cb.isPinningPhoto()) return;
    map.getCanvas().style.cursor = "pointer";
    const count = Number(e.features?.[0]?.properties?.point_count ?? 0);
    if (count > 0) {
      popup
        .setLngLat(e.lngLat)
        .setDOMContent(buildClusterPopupNode(count))
        .addTo(map);
    }
  });

  map.on("mouseleave", "route-photos-clusters", () => {
    popup.remove();
    map.getCanvas().style.cursor =
      cb.isDrawing() || cb.isPinningPhoto() ? "crosshair" : "";
  });

  map.on("click", "route-photos-clusters", (e) => {
    if (cb.isDrawing() || cb.isPinningPhoto()) return;
    const feat = e.features?.[0];
    const clusterId = feat?.properties?.cluster_id;
    if (typeof clusterId !== "number" || feat?.geometry.type !== "Point") return;
    const coords = feat.geometry.coordinates as [number, number];
    const src = map.getSource("route-photos") as
      | maplibregl.GeoJSONSource
      | undefined;
    if (!src) return;

    popup.remove();
    void src.getClusterExpansionZoom(clusterId).then((zoom) => {
      map.easeTo({ center: coords, zoom: Math.min(zoom, 16), duration: 350 });
    });
  });
}
