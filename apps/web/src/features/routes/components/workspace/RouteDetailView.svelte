<script lang="ts">
  import { ArrowLeft, Calendar, EyeOff, Printer, Tag, Users } from "@lucide/svelte";
  import { formatDuration } from "@/shared/geo/elevation";
  import { ActionMenu, Badge, Button, Chip } from "@/shared/ui";
  import { isShowcaseRouteId } from "@/features/demo/model/demoTypes";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import RouteJournalTab from "@/features/photos/components/RouteJournalTab.svelte";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import type { RouteSummary } from "../../api/routesApi";
  import { buildRouteMenuItems } from "../../lib/routeMenuItems";
  import { routeState } from "../../state/routes.svelte";

  let {
    copying,
    onBack,
    onEditActive,
    onOpenDetails,
    onOpenShare,
    onRequestDelete,
    onRequestLeave,
    onCopyRoute,
  }: {
    copying: boolean;
    onBack: () => void;
    onEditActive: () => void;
    onOpenDetails: (item: RouteSummary) => void;
    onOpenShare: (item: RouteSummary) => void;
    onRequestDelete: (item: RouteSummary) => void;
    onRequestLeave: (item: RouteSummary) => void;
    onCopyRoute: (item: RouteSummary) => void;
  } = $props();

  let item = $derived(routeState.activeRouteSummary);
  let showcaseMeta = $derived(
    demoStore.isDemoActive
      ? demoStore.getShowcaseMeta(routeState.activeRouteId)
      : null,
  );
  let isShowcase = $derived(isShowcaseRouteId(routeState.activeRouteId));

  let menuItems = $derived.by(() => {
    if (!item) return [];
    return buildRouteMenuItems(item, {
      demoMode: demoStore.isDemoActive,
      isEditingActive: routeState.isEditingSaved,
      copying,
      onEdit: onEditActive,
      onOpenDetails: () => onOpenDetails(item),
      onOpenShare: () => onOpenShare(item),
      onExportGpx: () => routeState.exportCurrentGpx(),
      onRequestDelete: () => onRequestDelete(item),
      onCopyRoute: () => onCopyRoute(item),
      onRequestLeave: () => onRequestLeave(item),
    });
  });
</script>

<div class="flex flex-col gap-3">
  <!-- Pasek powrotu i menu akcji -->
  <div class="flex items-center justify-between gap-2">
    <Button
      variant="ghost"
      size="sm"
      onclick={onBack}
      class="px-1.5"
    >
      <ArrowLeft size={14} />
      <span>Wszystkie trasy</span>
    </Button>

    <ActionMenu
      items={menuItems}
      label="Akcje dla wybranej trasy"
      triggerClass="h-7 w-7"
    />
  </div>

  <!-- Nagłówek i statystyki aktywnej trasy -->
  <div
    class="flex flex-col gap-2 rounded-md border border-line-subtle bg-elevated/45 px-3 py-2.5"
  >
    <h2 class="m-0 text-sm leading-snug font-semibold text-ink">
      {routeState.activeRouteName ?? "Wybrana trasa"}
    </h2>

    <div
      class="flex flex-wrap items-center gap-x-2.5 gap-y-1 font-mono text-[11px] text-ink-secondary tabular-nums"
    >
      <span>{routeState.distanceKm.toFixed(2)} km</span>
      {#if routeState.ascentM !== null}
        <span>↗ {Math.round(routeState.ascentM)} m</span>
      {/if}
      {#if routeState.descentM !== null}
        <span>↘ {Math.round(routeState.descentM)} m</span>
      {/if}
      {#if routeState.estimatedMinutes !== null}
        <span>{formatDuration(routeState.estimatedMinutes)}</span>
      {/if}
    </div>

    {#if demoStore.isDemoActive}
      <div class="flex flex-wrap items-center gap-1 pt-0.5">
        {#if isShowcase}
          <Badge tone="accent">Trasa pokazowa</Badge>
          {#if showcaseMeta?.region}
            <Badge tone="neutral">{showcaseMeta.region}</Badge>
          {/if}
        {:else}
          <Badge tone="neutral">Zapisana lokalnie w przeglądarce</Badge>
        {/if}
        {#each item?.tags ?? [] as tag (tag)}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-line-subtle bg-surface/65 px-1.5 text-[10px] leading-none text-ink-secondary"
          >
            <Tag size={9} class="text-ink-muted" />
            <span>{tag}</span>
          </span>
        {/each}
      </div>
    {:else if item && (item.trip_date || item.access_role !== "owner" || item.shared_with_count > 0 || item.print_count > 0 || item.planned_for_print || item.exclude_from_stats || item.tags.length > 0)}
      <div class="flex flex-wrap items-center gap-1 pt-0.5">
        {#if item.trip_date}
          <Chip
            size="xs"
            onclick={() => onOpenDetails(item)}
            title="Data wycieczki"
            class="font-mono tabular-nums"
          >
            <Calendar size={9} class="text-ink-muted" />
            <span>{formatTripDate(item.trip_date)}</span>
          </Chip>
        {/if}
        {#if item.access_role !== "owner"}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 text-[10px] leading-none font-medium text-info"
          >
            <Users size={9} />
            <span>
              {item.owner_display_name || item.owner_username}
              {item.access_role === "viewer" ? " · podgląd" : ""}
            </span>
          </span>
        {:else if item.shared_with_count > 0}
          <Chip tone="info" size="xs" onclick={() => onOpenShare(item)}>
            <Users size={9} />
            <span>Wspólna ({item.shared_with_count})</span>
          </Chip>
        {/if}
        {#if item.print_count > 0}
          <Chip tone="success" size="xs" onclick={() => onOpenDetails(item)}>
            <Printer size={10} />
            <span>
              Wydrukowano{item.print_count > 1 ? ` ×${item.print_count}` : ""}
            </span>
          </Chip>
        {/if}
        {#if item.planned_for_print}
          {#if routeState.canEditActiveRoute}
            <Chip
              tone="warning"
              size="xs"
              onclick={() => void routeState.togglePlannedForPrint(item.id)}
              title="Odznacz „Do wydruku”"
            >
              Do wydruku
            </Chip>
          {:else}
            <span
              class="inline-flex h-5 items-center rounded-sm border border-warning/35 bg-warning-soft px-1.5 text-[10px] leading-none font-medium text-warning"
            >
              Do wydruku
            </span>
          {/if}
        {/if}
        {#if item.exclude_from_stats}
          <Chip
            size="xs"
            onclick={() => void routeState.toggleExcludeFromStats(item.id)}
            title="Uwzględnij ponownie w statystykach"
          >
            <EyeOff size={9} />
            <span>Poza statystykami</span>
          </Chip>
        {/if}
        {#each item.tags as tag (tag)}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-line-subtle bg-surface/65 px-1.5 text-[10px] leading-none text-ink-secondary"
          >
            <Tag size={9} class="text-ink-muted" />
            <span>{tag}</span>
          </span>
        {/each}
      </div>
    {/if}
  </div>

  {#if demoStore.isDemoActive}
    <div
      class="flex flex-col gap-1.5 rounded-md border border-line-subtle bg-surface/65 px-3 py-2.5 text-xs leading-relaxed text-ink-secondary"
    >
      {#if showcaseMeta}
        <p class="m-0">{showcaseMeta.description}</p>
        <p class="m-0 text-[11px] text-ink-muted">
          Otwórz trasę w Studio 3D, aby dostosować kształt, skalę wysokości, kolory i pobrać gotowy model STL/3MF generowany lokalnie w przeglądarce.
        </p>
      {:else}
        <p class="m-0 text-[11px] text-ink-muted">
          Ta trasa jest zapisana wyłącznie lokalnie w Twojej przeglądarce. Otwórz ją w Studio 3D, aby pobrać teren i wygenerować model 3D.
        </p>
      {/if}
    </div>
  {:else}
    <RouteJournalTab />
  {/if}
</div>
