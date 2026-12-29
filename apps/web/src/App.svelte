<script lang="ts">
  import { onMount, untrack } from "svelte";
  import { LoaderCircle } from "@lucide/svelte";
  import { Router } from "sv-router";
  import "./router";
  import {
    connectRealtime,
    disconnectRealtime,
  } from "@/shared/api/realtimeClient";
  import { navigateTo } from "@/shared/navigation";
  import { initWebTelemetry } from "@/shared/telemetry";
  import AuthPage from "@/features/auth/components/AuthPage.svelte";
  import { adminState } from "@/features/admin/state/admin.svelte";
  import { adminMobileReleasesState } from "@/features/admin/state/adminMobileReleases.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { dashboardState } from "@/features/dashboard/state/dashboard.svelte";
  import TurnstileGateModal from "@/features/demo/components/TurnstileGateModal.svelte";
  import { DEMO_MAP_CONFIG } from "@/features/demo/model/demoMapConfig";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { mobileAppState } from "@/features/mobile-app/state/mobileApp.svelte";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { presetState } from "@/features/studio/state/presets.svelte";
  import { studioExportState } from "@/features/studio/state/studioExport.svelte";

  const DEMO_DISALLOWED_PATHS = new Set(["/dashboard", "/admin", "/app"]);
  let demoBootstrapped = false;

  onMount(() => {
    const unsubscribe = authState.onSessionCleared(() => {
      disconnectRealtime();
      mapState.reset();
      photoState.resetForLogout();
      routeState.resetForLogout();
      presetState.reset();
      studioExportState.reset();
      adminState.reset();
      adminMobileReleasesState.reset();
      mobileAppState.reset();
      dashboardState.reset();
      demoBootstrapped = false;
    });
    void (async () => {
      await authState.bootstrap();
      if (authState.status === "unauthenticated") {
        await demoStore.loadConfig();
      }
    })();
    return unsubscribe;
  });

  $effect(() => {
    const user = authState.user;
    if (authState.status === "authenticated" && user) {
      void initWebTelemetry();
      connectRealtime();
      if (mapState.hydratedForUserId !== user.id) {
        mapState.hydrateFromUserSettings(user.id, user.map_settings);
        if (user.map_settings?.layers?.show_all_routes) {
          void routeState.setShowAllRoutesOnMap(true, false, {
            persist: false,
          });
        }
        void mapState.loadRecentSearches(user.id);
      }
      if (!mapState.mapConfig) {
        void mapState.loadMapConfig();
      }
    }
  });

  $effect(() => {
    if (!demoStore.isDemoActive || demoBootstrapped) return;
    demoBootstrapped = true;

    untrack(() => {
      disconnectRealtime();
      mapState.hydrateForDemo(DEMO_MAP_CONFIG);

      if (typeof window !== "undefined") {
        const path = window.location.pathname.replace(/\/+$/, "").toLowerCase();
        if (DEMO_DISALLOWED_PATHS.has(path)) {
          void navigateTo("/", { replace: true });
        }
      }

      void (async () => {
        await demoStore.loadShowcaseManifest();
        await routeState.refreshSavedRoutes();
        const isMapLanding =
          typeof window === "undefined" ||
          !window.location.pathname.toLowerCase().startsWith("/studio/");
        if (
          isMapLanding &&
          !routeState.activeRouteId &&
          routeState.routeCoords.length === 0 &&
          demoStore.defaultShowcaseId
        ) {
          await routeState.loadSavedRoute(demoStore.defaultShowcaseId);
        }
      })();
    });
  });

  const isBooting = $derived(
    authState.status === "loading" ||
      (authState.status === "unauthenticated" && !demoStore.configLoaded),
  );
</script>

{#if isBooting}
  <div
    class="flex h-screen w-screen flex-col items-center justify-center gap-3 bg-canvas text-ink"
  >
    <LoaderCircle size={24} class="animate-spin text-accent" />
    <span class="text-xs text-ink-muted">Sprawdzanie sesji...</span>
  </div>
{:else if authState.status === "authenticated" || demoStore.isDemoActive}
  <Router />
  {#if demoStore.isDemoActive}
    <TurnstileGateModal />
  {/if}
{:else}
  <AuthPage />
{/if}
