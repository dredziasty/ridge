<script lang="ts">
  import { untrack } from "svelte";
  import * as maplibregl from "maplibre-gl";
  import "maplibre-gl/dist/maplibre-gl.css";
  import { Compass, Crosshair, Maximize2, Minimize2 } from "@lucide/svelte";
  import { ensurePmtilesProtocol } from "@/shared/geo/mapProtocol";
  import {
    computeCameraMaxZoom,
    createRasterStyle,
  } from "@/shared/geo/mapStyles";
  import { createTileTransformRequest } from "@/shared/geo/trailsAsset";
  import { Button } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { buildCropFootprint } from "../engine/cropFootprint";
  import {
    buildMiniPlacePopupNode,
    setupCropMiniMapLayers,
    syncCropFootprintLayers,
    syncMiniMapPlaces,
    syncMiniMapRouteColor,
  } from "../engine/cropMiniMapLayers";
  import type { BaseShape, DemCropQuery, RoutePlace } from "../model/studioTypes";

  let {
    routeCoords,
    crop,
    shape,
    cornerRadiusMm,
    sizeMm,
    routePlaces = [],
    selectedPeakIds = new Set<string>(),
    onTogglePeakMarker,
  }: {
    routeCoords: [number, number][];
    crop: DemCropQuery;
    shape: BaseShape;
    cornerRadiusMm: number;
    sizeMm: number;
    routePlaces?: RoutePlace[];
    selectedPeakIds?: Set<string>;
    onTogglePeakMarker?: (place: RoutePlace) => void;
  } = $props();

  let containerEl: HTMLDivElement | undefined = $state();
  let map: maplibregl.Map | null = null;
  let styleReady = $state(false);
  let expanded = $state(false);
  let userMovedMap = $state(false);

  let footprint = $derived(
    buildCropFootprint(routeCoords, crop, shape, cornerRadiusMm, sizeMm),
  );

  let dimensionsLabel = $derived.by(() => {
    if (!footprint) return "";
    const wKm = (footprint.proj.widthM / 1000).toFixed(1);
    const dKm = (footprint.proj.depthM / 1000).toFixed(1);
    return `${wKm} × ${dKm} km`;
  });

  function fitToFootprint(animate = false) {
    if (!map || !footprint) return;
    userMovedMap = false;
    map.fitBounds(footprint.bounds, {
      padding: expanded ? 48 : 26,
      maxZoom: Math.min(16, map.getMaxZoom()),
      duration: animate ? 260 : 0,
    });
  }

  $effect(() => {
    const el = containerEl;
    const cfg = mapState.mapConfig;
    if (!el || !cfg) return;

    ensurePmtilesProtocol();

    const preferredBasemapObj =
      cfg.basemaps.find((b) => b.id === mapState.basemap && b.enabled) ??
      cfg.basemaps.find((b) => b.enabled);
    const preferredBasemap = preferredBasemapObj?.id ?? "freemap";

    const m = new maplibregl.Map({
      container: el,
      style: createRasterStyle(cfg.basemaps, preferredBasemap),
      center: untrack(() =>
        footprint
          ? [footprint.proj.centerLon, footprint.proj.centerLat]
          : [19.95, 49.25],
      ),
      zoom: 12,
      maxZoom: computeCameraMaxZoom(preferredBasemapObj),
      pitch: 0,
      maxPitch: 0,
      dragRotate: false,
      pitchWithRotate: false,
      attributionControl: false,
      transformRequest: createTileTransformRequest(!demoStore.isDemoActive),
    });

    map = m;

    const popup = new maplibregl.Popup({
      closeButton: false,
      closeOnClick: false,
      offset: 8,
      className: "ridge-map-popup",
    });

    m.on("dragstart", () => {
      userMovedMap = true;
    });
    m.on("wheel", () => {
      userMovedMap = true;
    });

    m.once("style.load", () => {
      setupCropMiniMapLayers(m, untrack(() => mapState.displayRouteColor));
      styleReady = true;
      fitToFootprint(false);
    });

    m.on("mouseenter", "mini-places-layer", (e) => {
      m.getCanvas().style.cursor = "pointer";
      const props = e.features?.[0]?.properties;
      if (!props) return;
      const node = buildMiniPlacePopupNode(
        String(props.name ?? ""),
        props.elevation_m,
      );
      popup.setLngLat(e.lngLat).setDOMContent(node).addTo(m);
    });

    m.on("mouseleave", "mini-places-layer", () => {
      popup.remove();
      m.getCanvas().style.cursor = "";
    });

    m.on("click", "mini-places-layer", (e) => {
      const id = e.features?.[0]?.properties?.id;
      if (typeof id !== "string" || !onTogglePeakMarker) return;
      const found = routePlaces.find((p) => p.id === id);
      if (found) onTogglePeakMarker(found);
    });

    return () => {
      styleReady = false;
      popup.remove();
      m.remove();
      map = null;
    };
  });

  // Resize MapLibre smoothly when toggling compact <-> expanded view
  $effect(() => {
    void expanded;
    if (!map || !styleReady) return;
    requestAnimationFrame(() => {
      map?.resize();
      if (!userMovedMap) fitToFootprint(false);
    });
  });

  // 60 fps local updates of footprint polygon, route line, and front-edge indicator
  $effect(() => {
    const fp = footprint;
    const coords = routeCoords;
    const curShape = shape;
    if (!map || !styleReady) return;

    syncCropFootprintLayers(map, fp, coords, curShape);

    if (fp && !userMovedMap) {
      map.fitBounds(fp.bounds, {
        padding: expanded ? 48 : 26,
        maxZoom: Math.min(16, map.getMaxZoom()),
        duration: 0,
      });
    }
  });

  // Update nearby peaks/huts/saddles dots on mini-map
  $effect(() => {
    const places = routePlaces;
    const selected = selectedPeakIds;
    if (!map || !styleReady) return;
    syncMiniMapPlaces(map, places, selected);
  });

  $effect(() => {
    const color = mapState.displayRouteColor;
    if (!map || !styleReady) return;
    syncMiniMapRouteColor(map, color);
  });
</script>

{#if routeCoords.length >= 2}
  <div
    class={[
      "relative overflow-hidden rounded-md border border-line bg-canvas transition-all",
      expanded ? "h-[320px]" : "h-[192px]",
    ]}
  >
    <div bind:this={containerEl} class="h-full w-full"></div>

    <!-- Top-left info badge: dimensions + front edge legend -->
    <div
      class="pointer-events-none absolute top-2 left-2 z-10 flex items-center gap-2 rounded-sm border border-line bg-glass/90 px-2 py-0.5 font-mono text-[10px] text-ink backdrop-blur-sm tabular-nums"
    >
      <span>{dimensionsLabel}</span>
      <span class="inline-flex items-center gap-1 text-info">
        <span class="inline-block h-0.5 w-2.5 rounded-full bg-info"></span>
        <span>przód</span>
      </span>
    </div>

    <!-- Top-right controls: north indicator, recenter, expand -->
    <div class="absolute top-2 right-2 z-10 flex items-center gap-1">
      <div
        title="Północ u góry (mapa 2D)"
        class="flex h-6 w-6 items-center justify-center rounded-sm border border-line bg-glass/90 text-ink-muted backdrop-blur-sm"
      >
        <Compass size={12} />
      </div>
      <Button
        variant="glass"
        size="icon-xs"
        rounded="sm"
        onclick={() => fitToFootprint(true)}
        title="Dopasuj widok do kadru"
        aria-label="Dopasuj widok do kadru"
        class="bg-glass/90 text-ink-secondary shadow-none backdrop-blur-sm"
      >
        <Crosshair size={12} />
      </Button>
      <Button
        variant="glass"
        size="icon-xs"
        rounded="sm"
        onclick={() => (expanded = !expanded)}
        title={expanded ? "Zmniejsz mini-mapę" : "Powiększ mini-mapę"}
        aria-label={expanded ? "Zmniejsz mini-mapę" : "Powiększ mini-mapę"}
        class="bg-glass/90 text-ink-secondary shadow-none backdrop-blur-sm"
      >
        {#if expanded}
          <Minimize2 size={12} />
        {:else}
          <Maximize2 size={12} />
        {/if}
      </Button>
    </div>

    {#if !mapState.mapConfig}
      <div
        class="absolute inset-0 flex items-center justify-center bg-canvas/75 text-[11px] text-ink-muted"
      >
        Ładowanie podkładu mapy...
      </div>
    {/if}
  </div>
{/if}
