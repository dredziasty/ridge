<script lang="ts">
  import { onDestroy, onMount, untrack } from "svelte";
  import * as maplibregl from "maplibre-gl";
  import "maplibre-gl/dist/maplibre-gl.css";
  import { ensurePmtilesProtocol } from "@/shared/geo/mapProtocol";
  import {
    basemapSourceSignature,
    computeCameraMaxZoom,
    createRasterStyle,
    MAX_ZOOM_LIMIT,
  } from "@/shared/geo/mapStyles";
  import { createTileTransformRequest } from "@/shared/geo/trailsAsset";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { attachMapInteractions } from "../lib/interactions";
  import {
    setLayerVisibility,
    setupMapOverlays,
    syncBasemapSources,
    syncLayerVisibility,
    syncRouteColorPaint,
  } from "../lib/layers";
  import { attachPhotoInteractions } from "../lib/photoInteractions";
  import {
    setupPhotoLayers,
    syncRoutePhotosGeoJson,
  } from "../lib/photoLayers";
  import {
    createPhotoPinIconManager,
    ensurePhotoPinFallbackImage,
    type PhotoPinIconManager,
  } from "../lib/photoPinIcons";
  import {
    fitMapToAllRoutes,
    fitMapToRoute,
    syncAllRoutesGeoJson,
    syncHoverPointGeoJson,
    syncRouteAndWaypointsGeoJson,
    syncRoutePoisGeoJson,
    syncSearchPlaceGeoJson,
  } from "../lib/syncGeoJson";
  import { mapState } from "../state/map.svelte";

  let mapContainer: HTMLDivElement;
  let map: maplibregl.Map | null = null;
  let photoPinManager: PhotoPinIconManager | null = null;
  let styleReady = $state(false);
  const appliedBasemapSignatures = new Map<string, string>();
  let lastApplied3D: boolean | null = null;
  let lastAppliedExaggeration: number | null = null;

  onMount(() => {
    ensurePmtilesProtocol();

    const basemaps = mapState.mapConfig?.basemaps ?? [];
    const activeBasemap = basemaps.find((b) => b.id === mapState.basemap);

    appliedBasemapSignatures.clear();
    for (const b of basemaps) {
      if (b.kind !== "raster") continue;
      appliedBasemapSignatures.set(`base-${b.id}`, basemapSourceSignature(b));
    }

    const m = new maplibregl.Map({
      container: mapContainer,
      style: createRasterStyle(basemaps, mapState.basemap),
      center: [19.95, 49.25],
      zoom: 11,
      maxZoom: computeCameraMaxZoom(activeBasemap),
      pitch: mapState.is3D ? 45 : 0,
      maxPitch: mapState.is3D ? 75 : 0,
      attributionControl: false,
      maxTileCacheZoomLevels: 8,
      fadeDuration: 150,
      cancelPendingTileRequestsWhileZooming: true,
      transformRequest: createTileTransformRequest(!demoStore.isDemoActive),
    });
    map = m;

    m.addControl(new maplibregl.AttributionControl({ compact: true }), "bottom-right");
    const attribEl = mapContainer.querySelector(".maplibregl-ctrl-attrib");
    if (attribEl) {
      attribEl.classList.add("maplibregl-compact");
      attribEl.classList.remove("maplibregl-compact-show");
      attribEl.removeAttribute("open");
    }

    const syncCamera = () => {
      mapState.bearing = m.getBearing();
      mapState.pitch = m.getPitch();
    };
    m.on("rotate", syncCamera);
    m.on("pitch", syncCamera);
    syncCamera();

    mapState.registerCameraActions({
      zoomIn: () => m.zoomIn({ duration: 220 }),
      zoomOut: () => m.zoomOut({ duration: 220 }),
      resetNorth: () =>
        m.easeTo({ bearing: 0, pitch: mapState.is3D ? 45 : 0, duration: 350 }),
      flyTo: (lon, lat, zoom = 13) =>
        m.flyTo({
          center: [lon, lat],
          zoom: Math.min(zoom, m.getMaxZoom() ?? MAX_ZOOM_LIMIT),
          duration: 900,
        }),
    });

    m.once("style.load", () => {
      ensurePhotoPinFallbackImage(m);
      if (mapState.mapConfig) {
        setupMapOverlays(m, mapState.mapConfig, {
          is3D: mapState.is3D,
          exaggeration: mapState.exaggeration,
          layers: mapState.layers,
          showAllRoutes: routeState.showAllRoutesOnMap,
          routeColor: routeState.routeColor,
          displayRouteColor: mapState.displayRouteColor,
        });
        setupPhotoLayers(m, mapState.layers.route && mapState.layers.photos);
      }
      styleReady = true;
    });

    photoPinManager = createPhotoPinIconManager(m, () => {
      if (!map || !styleReady) return;
      syncRoutePhotosGeoJson(
        map,
        untrack(() => photoState.photos),
        untrack(() => photoState.hoveredPhotoId),
        untrack(() => photoState.selectedPhotoId),
      );
    });

    attachMapInteractions(m, {
      isDrawing: () => mapState.isDrawing,
      isPinningPhoto: () => photoState.pinningPhotoId !== null,
      canEditWaypoints: () => routeState.canEditWaypoints,
      getWaypoints: () => routeState.waypoints,
      onMoveWaypoint: (idx, coord) => void routeState.moveWaypoint(idx, coord),
      onRemoveWaypoint: (idx) => void routeState.removeWaypoint(idx),
      onInsertWaypoint: (coord) => void routeState.insertWaypointOnRoute(coord),
      onAddPoint: (coord) => void routeState.addPoint(coord),
      onCommitPhotoPin: (coord) => void photoState.commitPin(coord[0], coord[1]),
      onHoverLngLat: (coord) => routeState.setHoverFromLngLat(coord),
      onClearHover: () => (routeState.hoverDistanceM = null),
      onSelectSavedRoute: (id) => void routeState.loadSavedRoute(id),
    });

    attachPhotoInteractions(m, {
      isDrawing: () => mapState.isDrawing,
      isPinningPhoto: () => photoState.pinningPhotoId !== null,
      onHoverPhoto: (id) => (photoState.hoveredPhotoId = id),
      onSelectPhoto: (id) => photoState.openLightbox(id),
    });
  });

  onDestroy(() => {
    photoPinManager?.dispose();
    photoPinManager = null;
    mapState.registerCameraActions(null);
    map?.remove();
    map = null;
  });

  $effect(() => {
    const basemaps = mapState.mapConfig?.basemaps ?? [];
    if (!map || !styleReady) return;
    syncBasemapSources(map, basemaps, mapState.basemap, appliedBasemapSignatures);
  });

  $effect(() => {
    const active = mapState.basemap;
    const basemaps = mapState.mapConfig?.basemaps ?? [];
    if (!map || !styleReady) return;
    for (const b of basemaps) {
      setLayerVisibility(map, `base-${b.id}`, b.id === active);
    }
    map.setMaxZoom(computeCameraMaxZoom(basemaps.find((b) => b.id === active)));
  });

  $effect(() => {
    const layers = { ...mapState.layers };
    if (!map || !styleReady) return;
    syncLayerVisibility(map, layers);
  });

  $effect(() => {
    const coords = routeState.routeCoords;
    const waypoints = routeState.waypoints;
    const trimRange = routeState.trimRangeM;
    const cumDistances = routeState.cumulativeDistancesM;
    const totalRefM = routeState.totalReferenceDistanceM;
    if (!map || !styleReady) return;
    syncRouteAndWaypointsGeoJson(
      map,
      coords,
      waypoints,
      trimRange,
      cumDistances,
      totalRefM,
    );
  });

  $effect(() => {
    const pois = routeState.routeProfilePlaces;
    const hoveredId = routeState.hoveredPoiId;
    if (!map || !styleReady) return;
    syncRoutePoisGeoJson(map, pois, hoveredId);
  });

  $effect(() => {
    const hp = routeState.hoverPoint;
    if (!map || !styleReady) return;
    syncHoverPointGeoJson(map, hp);
  });

  $effect(() => {
    const color = routeState.routeColor;
    const displayColor = mapState.displayRouteColor;
    if (!map || !styleReady) return;
    syncRouteColorPaint(map, color, displayColor);
  });

  $effect(() => {
    const is3D = mapState.is3D;
    if (!map || !styleReady) return;

    if (lastApplied3D === null) {
      lastApplied3D = is3D;
      lastAppliedExaggeration = untrack(() => mapState.exaggeration);
      if (!is3D) {
        map.setTerrain(null);
        map.touchPitch.disable();
        map.setPitch(0);
        map.setMaxPitch(0);
      }
      return;
    }

    if (lastApplied3D === is3D) return;
    lastApplied3D = is3D;

    if (is3D) {
      const ex = untrack(() => mapState.exaggeration);
      lastAppliedExaggeration = ex;
      map.setMaxPitch(75);
      map.touchPitch.enable();
      map.setTerrain({ source: "terrainDem", exaggeration: ex });
      map.easeTo({ pitch: 45, duration: 450 });
    } else {
      map.setTerrain(null);
      map.touchPitch.disable();
      map.easeTo({ pitch: 0, bearing: 0, duration: 450 });
      map.once("moveend", () => {
        if (!mapState.is3D) map?.setMaxPitch(0);
      });
    }
  });

  $effect(() => {
    const ex = mapState.exaggeration;
    const is3D = mapState.is3D;
    if (!map || !styleReady || !is3D || lastAppliedExaggeration === ex) return;
    lastAppliedExaggeration = ex;
    map.setTerrain({ source: "terrainDem", exaggeration: ex });
  });

  $effect(() => {
    const drawing = mapState.isDrawing;
    const pinning = photoState.pinningPhotoId !== null;
    if (!map || !styleReady) return;
    map.getCanvas().style.cursor = drawing || pinning ? "crosshair" : "";
  });

  $effect(() => {
    const photos = photoState.photos;
    const hoveredId = photoState.hoveredPhotoId;
    const selectedId = photoState.selectedPhotoId;
    if (!map || !styleReady) return;
    photoPinManager?.sync(photos);
    syncRoutePhotosGeoJson(map, photos, hoveredId, selectedId);
  });

  $effect(() => {
    const place = mapState.selectedPlace;
    if (!map || !styleReady) return;
    syncSearchPlaceGeoJson(map, place);
  });

  $effect(() => {
    const visible = routeState.showAllRoutesOnMap;
    const geometries = routeState.allRouteGeometries;
    const activeId = routeState.activeRouteId;
    const allowedIds = routeState.filteredRouteIdSet;
    if (!map || !styleReady) return;
    syncAllRoutesGeoJson(map, visible, geometries, activeId, allowedIds);
  });

  $effect(() => {
    const trigger = routeState.fitAllRoutesTrigger;
    const geometries = untrack(() => routeState.allRouteGeometries);
    const allowedIds = untrack(() => routeState.filteredRouteIdSet);
    if (!map || !styleReady || trigger === 0) return;
    fitMapToAllRoutes(map, geometries, allowedIds);
  });

  $effect(() => {
    const trigger = mapState.fitRouteTrigger;
    const coords = untrack(() => routeState.routeCoords);
    if (!map || !styleReady || trigger === 0 || coords.length < 2) return;
    fitMapToRoute(map, coords);
  });
</script>

<div class="relative h-full w-full">
  <div class="h-full w-full" bind:this={mapContainer}></div>
</div>
