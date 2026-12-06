<script lang="ts">
  import { Modal } from "@/shared/ui";
  import type { StudioConfig } from "@/features/studio/model/studioTypes";
  import type { RouteSummary } from "../api/routesApi";
  import PrintHistorySection from "./PrintHistorySection.svelte";
  import RouteMetaSection from "./RouteMetaSection.svelte";

  let {
    routeItem,
    onClose,
    onOpenStudioWithConfig,
  }: {
    routeItem: RouteSummary | null;
    onClose: () => void;
    onOpenStudioWithConfig: (
      routeId: string,
      config?: StudioConfig | null,
    ) => void;
  } = $props();

  let plannedForPrint = $state(false);
  let isSavingMeta = $state(false);
  let isSavingPrint = $state(false);

  const canEdit = $derived(routeItem?.access_role !== "viewer");
</script>

<Modal
  open={routeItem !== null}
  title="Szczegóły trasy i dziennik wydruków"
  dismissible={!isSavingMeta && !isSavingPrint}
  {onClose}
>
  {#if routeItem}
    <div class="flex flex-col gap-4">
      <RouteMetaSection
        {routeItem}
        {canEdit}
        bind:plannedForPrint
        bind:isSavingMeta
      />

      <PrintHistorySection
        routeId={routeItem.id}
        {canEdit}
        bind:plannedForPrint
        bind:isSavingPrint
        onOpenStudioWithConfig={(id, cfg) => {
          onClose();
          onOpenStudioWithConfig(id, cfg);
        }}
      />
    </div>
  {/if}
</Modal>
