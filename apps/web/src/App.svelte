<script lang="ts">
  import { onMount } from "svelte";
  import { LoaderCircle } from "@lucide/svelte";
  import { Router } from "sv-router";
  import "./router";
  import {
    connectRealtime,
    disconnectRealtime,
  } from "@/shared/api/realtimeClient";
  import AuthPage from "@/features/auth/components/AuthPage.svelte";
  import { adminState } from "@/features/admin/state/admin.svelte";
  import { adminMobileReleasesState } from "@/features/admin/state/adminMobileReleases.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { dashboardState } from "@/features/dashboard/state/dashboard.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { mobileAppState } from "@/features/mobile-app/state/mobileApp.svelte";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import { presetState } from "@/features/studio/state/presets.svelte";
  import { studioExportState } from "@/features/studio/state/studioExport.svelte";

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
    });
    void authState.bootstrap();
    return unsubscribe;
  });

  $effect(() => {
    const user = authState.user;
    if (authState.status === "authenticated" && user) {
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
</script>

{#if authState.status === "loading"}
  <div
    class="flex h-screen w-screen flex-col items-center justify-center gap-3 bg-canvas text-ink"
  >
    <LoaderCircle size={24} class="animate-spin text-accent" />
    <span class="text-xs text-ink-muted">Sprawdzanie sesji...</span>
  </div>
{:else if authState.status === "authenticated"}
  <Router />
{:else}
  <AuthPage />
{/if}
