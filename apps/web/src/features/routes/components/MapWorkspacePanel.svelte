<script lang="ts">
  import { onMount } from "svelte";
  import { Button, Modal } from "@/shared/ui";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import type { StudioConfig } from "@/features/studio/model/studioTypes";
  import type { RouteSummary } from "../api/routesApi";
  import { routeState } from "../state/routes.svelte";
  import RoutePrintsModal from "./RoutePrintsModal.svelte";
  import RouteShareModal from "./RouteShareModal.svelte";
  import RouteDetailView from "./workspace/RouteDetailView.svelte";
  import RoutePlannerTab from "./workspace/RoutePlannerTab.svelte";
  import RoutesListTab from "./workspace/RoutesListTab.svelte";
  import WorkspaceFooter from "./workspace/WorkspaceFooter.svelte";
  import WorkspaceHeader, {
    type WorkspaceTab,
  } from "./workspace/WorkspaceHeader.svelte";

  let {
    activeTab = $bindable<WorkspaceTab>("routes"),
    routeName = $bindable(""),
    collapsed = $bindable(false),
    onOpenStudio,
    onImportFile,
  }: {
    activeTab?: WorkspaceTab;
    routeName?: string;
    collapsed?: boolean;
    onOpenStudio: () => void;
    onImportFile: (file: File) => Promise<void>;
  } = $props();

  let fileInput: HTMLInputElement | undefined = $state();
  let pendingDelete = $state<RouteSummary | null>(null);
  let pendingLeave = $state<RouteSummary | null>(null);
  let isDeleting = $state(false);
  let isLeaving = $state(false);
  let copyingId = $state<string | null>(null);
  let detailsRouteId = $state<string | null>(null);
  let shareRouteId = $state<string | null>(null);

  let detailsRoute = $derived(
    detailsRouteId
      ? (routeState.savedRoutes.find((r) => r.id === detailsRouteId) ?? null)
      : null,
  );
  let shareRoute = $derived(
    shareRouteId
      ? (routeState.savedRoutes.find(
          (r) => r.id === shareRouteId && r.access_role === "owner",
        ) ?? null)
      : null,
  );

  onMount(() => {
    void routeState.refreshSavedRoutes();
    if (!demoStore.isDemoActive) {
      void photoState.refreshCounts();
    }
  });

  function startNewRoute() {
    routeState.clearRoute();
    routeName = "";
    activeTab = "plan";
  }

  async function handleFileChange(e: Event) {
    const input = e.currentTarget as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    await onImportFile(file);
    input.value = "";
  }

  async function openRouteInStudio(
    id: string,
    configOverride?: StudioConfig | null,
  ) {
    routeState.setPendingStudioConfigOverride(configOverride ?? null);
    if (routeState.activeRouteId !== id) {
      await routeState.loadSavedRoute(id);
    }
    onOpenStudio();
  }

  function openDetailsForActiveRoute() {
    if (routeState.activeRouteId) detailsRouteId = routeState.activeRouteId;
  }

  function openShareForActiveRoute() {
    const found = routeState.activeRouteSummary;
    if (found && found.access_role === "owner") shareRouteId = found.id;
  }

  function startEditingActiveRoute() {
    if (!routeState.activeRouteId || !routeState.canEditActiveRoute) return;
    routeState.beginEditingSavedRoute();
    activeTab = "plan";
  }

  async function startEditingRoute(item: RouteSummary) {
    if (item.access_role === "viewer") return;
    if (routeState.activeRouteId !== item.id) {
      await routeState.loadSavedRoute(item.id);
    }
    startEditingActiveRoute();
  }

  async function handleCopyRoute(item: RouteSummary) {
    if (copyingId) return;
    copyingId = item.id;
    try {
      const copied = await routeState.copyRouteToMine(item.id);
      if (copied) await routeState.loadSavedRoute(copied.id);
    } finally {
      copyingId = null;
    }
  }

  async function confirmLeave() {
    if (!pendingLeave || isLeaving) return;
    isLeaving = true;
    try {
      await routeState.leaveRoute(pendingLeave.id);
      pendingLeave = null;
    } finally {
      isLeaving = false;
    }
  }

  async function confirmDelete() {
    if (!pendingDelete || isDeleting) return;
    isDeleting = true;
    try {
      await routeState.removeSavedRoute(pendingDelete.id);
      pendingDelete = null;
    } finally {
      isDeleting = false;
    }
  }
</script>

<input
  bind:this={fileInput}
  type="file"
  accept=".gpx"
  hidden
  onchange={handleFileChange}
/>

{#if !collapsed}
  <aside
    class="pointer-events-auto absolute top-3 bottom-3 left-3 z-20 flex w-[332px] max-w-[calc(100vw-24px)] flex-col overflow-hidden rounded-lg border border-line bg-glass shadow-panel backdrop-blur-md"
  >
    <WorkspaceHeader bind:activeTab onCollapse={() => (collapsed = true)} />

    <div class="flex flex-1 flex-col gap-3.5 overflow-y-auto px-3.5 py-3">
      {#if activeTab === "routes"}
        {#if routeState.activeRouteId}
          <RouteDetailView
            copying={copyingId === routeState.activeRouteId}
            onBack={() => routeState.clearRoute()}
            onEditActive={startEditingActiveRoute}
            onOpenDetails={(item) => (detailsRouteId = item.id)}
            onOpenShare={(item) => (shareRouteId = item.id)}
            onRequestDelete={(item) => (pendingDelete = item)}
            onRequestLeave={(item) => (pendingLeave = item)}
            onCopyRoute={(item) => void handleCopyRoute(item)}
          />
        {:else}
          <RoutesListTab
            {copyingId}
            onStartNewRoute={startNewRoute}
            onRequestImport={() => fileInput?.click()}
            onOpenRouteInStudio={(id) => void openRouteInStudio(id)}
            onEditRoute={(item) => void startEditingRoute(item)}
            onExportGpx={(item) => void routeState.exportRouteGpxById(item.id)}
            onOpenDetails={(item) => (detailsRouteId = item.id)}
            onOpenShare={(item) => (shareRouteId = item.id)}
            onRequestDelete={(item) => (pendingDelete = item)}
            onRequestLeave={(item) => (pendingLeave = item)}
            onCopyRoute={(item) => void handleCopyRoute(item)}
          />
        {/if}
      {:else}
        <RoutePlannerTab
          bind:routeName
          onStartNewRoute={startNewRoute}
          onEditActive={startEditingActiveRoute}
          onSavedEdited={() => (activeTab = "routes")}
          {onOpenStudio}
        />
      {/if}
    </div>

    {#if routeState.activeRouteId}
      <WorkspaceFooter
        compact={activeTab === "routes"}
        copying={copyingId === routeState.activeRouteId}
        {onOpenStudio}
        onEditActive={startEditingActiveRoute}
        onShareActive={openShareForActiveRoute}
        onOpenDetailsActive={openDetailsForActiveRoute}
        onRequestDelete={(item) => (pendingDelete = item)}
        onRequestLeave={(item) => (pendingLeave = item)}
        onCopyRoute={(item) => void handleCopyRoute(item)}
      />
    {/if}
  </aside>
{/if}

<RoutePrintsModal
  routeItem={detailsRoute}
  onClose={() => (detailsRouteId = null)}
  onOpenStudioWithConfig={(id, cfg) => void openRouteInStudio(id, cfg)}
/>

<RouteShareModal
  routeItem={shareRoute}
  onClose={() => (shareRouteId = null)}
/>

<Modal
  open={pendingLeave !== null}
  title="Opuścić udostępnioną trasę?"
  dismissible={!isLeaving}
  onClose={() => (pendingLeave = null)}
>
  {#if pendingLeave}
    <p class="m-0">
      Trasa <strong class="text-ink">{pendingLeave.name}</strong> zniknie z
      Twojej listy. Oryginał właściciela ({pendingLeave.owner_display_name ||
        pendingLeave.owner_username}) pozostanie nienaruszony.
    </p>
  {/if}

  {#snippet footer()}
    <Button
      variant="secondary"
      onclick={() => (pendingLeave = null)}
      disabled={isLeaving}
    >
      Anuluj
    </Button>
    <Button variant="danger" onclick={confirmLeave} disabled={isLeaving}>
      {isLeaving ? "Opuszczanie..." : "Opuść"}
    </Button>
  {/snippet}
</Modal>

<Modal
  open={pendingDelete !== null}
  title="Usunąć trasę?"
  dismissible={!isDeleting}
  onClose={() => (pendingDelete = null)}
>
  {#if pendingDelete}
    <p class="m-0">
      Czy na pewno chcesz usunąć trasę
      <strong class="text-ink">{pendingDelete.name}</strong>
      ({pendingDelete.distance_km.toFixed(2)} km)? Tej operacji nie można cofnąć.
    </p>
  {/if}

  {#snippet footer()}
    <Button
      variant="secondary"
      onclick={() => (pendingDelete = null)}
      disabled={isDeleting}
    >
      Anuluj
    </Button>
    <Button variant="danger" onclick={confirmDelete} disabled={isDeleting}>
      {isDeleting ? "Usuwanie..." : "Usuń"}
    </Button>
  {/snippet}
</Modal>
