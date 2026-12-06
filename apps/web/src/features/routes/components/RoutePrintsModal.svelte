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
  title="Szczegóły i wydruki"
  size="xl"
  dismissible={!isSavingMeta && !isSavingPrint}
  {onClose}
>
  {#if routeItem}
    <div class="grid grid-cols-1 gap-5 md:grid-cols-2 md:gap-6">
      <RouteMetaSection
        {routeItem}
        {canEdit}
        bind:plannedForPrint
        bind:isSavingMeta
      />

      <div
        class="border-t border-line-subtle pt-4 md:border-t-0 md:border-l md:pt-0 md:pl-6"
      >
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
    </div>
  {/if}
</Modal>
