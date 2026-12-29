<script lang="ts">
  import { Box, Calendar, Camera, EyeOff, Printer, Users } from "@lucide/svelte";
  import { preloadRoute } from "@/shared/navigation";
  import { ActionMenu, Badge, Button, Chip, Pressable } from "@/shared/ui";
  import { isShowcaseRouteId } from "@/features/demo/model/demoTypes";
  import { demoStore } from "@/features/demo/state/demoStore.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import type { RouteSummary } from "../../api/routesApi";
  import { buildRouteMenuItems } from "../../lib/routeMenuItems";
  import { routeState } from "../../state/routes.svelte";
  import RouteThumbnail from "../RouteThumbnail.svelte";

  let {
    item,
    isActive,
    copying,
    onOpenStudio,
    onEdit,
    onExportGpx,
    onOpenDetails,
    onOpenShare,
    onRequestDelete,
    onRequestLeave,
    onCopyRoute,
  }: {
    item: RouteSummary;
    isActive: boolean;
    copying: boolean;
    onOpenStudio: () => void;
    onEdit: () => void;
    onExportGpx: () => void;
    onOpenDetails: () => void;
    onOpenShare: () => void;
    onRequestDelete: () => void;
    onRequestLeave: () => void;
    onCopyRoute: () => void;
  } = $props();

  let photoCount = $derived(
    demoStore.isDemoActive ? 0 : (photoState.countsByRouteId[item.id] ?? 0),
  );
  let isShowcase = $derived(isShowcaseRouteId(item.id));

  let menuItems = $derived(
    buildRouteMenuItems(item, {
      demoMode: demoStore.isDemoActive,
      copying,
      onEdit,
      onOpenDetails,
      onOpenShare,
      onExportGpx,
      onRequestDelete,
      onCopyRoute,
      onRequestLeave,
    }),
  );
</script>

<li
  class={[
    "group flex flex-col gap-1.5 rounded-md border px-2.5 py-2 transition-colors",
    isActive
      ? "border-accent/50 bg-accent-soft/60"
      : "border-line-subtle bg-elevated/45 hover:border-line hover:bg-elevated",
  ]}
>
  <div class="flex items-center gap-1.5">
    <Pressable
      aria-pressed={isActive}
      title={item.name}
      onclick={() => {
        mapState.isDrawing = false;
        if (isActive && !routeState.isEditingSaved) {
          routeState.clearRoute();
        } else {
          void routeState.loadSavedRoute(item.id);
        }
      }}
      class="flex min-w-0 flex-1 items-center gap-2.5 rounded-sm bg-transparent p-0 text-left"
    >
      <RouteThumbnail
        path={item.thumbnail_path}
        active={isActive}
        routeColor={mapState.displayRouteColor}
      />
      <span class="flex min-w-0 flex-1 flex-col gap-0.5">
        <strong
          class="truncate text-[13px] font-medium text-ink"
          title={item.name}
        >
          {item.name}
        </strong>
        <span
          class="truncate whitespace-nowrap font-mono text-[11px] text-ink-muted tabular-nums"
        >
          {item.distance_km.toFixed(2)} km
          {#if item.ascent_m !== null && item.ascent_m !== undefined}
            · ↗ {Math.round(item.ascent_m)} m
          {/if}
        </span>
      </span>
    </Pressable>

    <div class="flex shrink-0 items-center gap-0.5">
      <Button
        variant="ghost"
        size="icon-sm"
        title="Otwórz w Studio 3D"
        aria-label={`Otwórz ${item.name} w Studio 3D`}
        onclick={onOpenStudio}
        onpointerenter={() => void preloadRoute("/studio/:id")}
        class="text-ink-muted hover:bg-hover hover:text-accent"
      >
        <Box size={15} />
      </Button>

      <ActionMenu
        items={menuItems}
        label={`Więcej akcji dla trasy ${item.name}`}
      />
    </div>
  </div>

  {#if demoStore.isDemoActive}
    {#if isShowcase || (item.tags?.length ?? 0) > 0}
      <div class="flex flex-wrap items-center gap-1">
        {#if isShowcase}
          <Badge tone="accent">Przykładowa</Badge>
        {/if}
        {#each (item.tags ?? []).slice(0, 3) as tag (tag)}
          <Chip
            size="xs"
            active={routeState.selectedTagFilter === tag}
            onclick={() =>
              (routeState.selectedTagFilter =
                routeState.selectedTagFilter === tag ? null : tag)}
          >
            {tag}
          </Chip>
        {/each}
      </div>
    {/if}
  {:else if item.access_role !== "owner" || item.shared_with_count > 0 || (item.tags?.length ?? 0) > 0 || item.planned_for_print || item.exclude_from_stats || (item.print_count ?? 0) > 0 || photoCount > 0 || item.trip_date}
    <div class="flex flex-wrap items-center gap-1">
      {#if item.trip_date}
        <span
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-line-subtle bg-surface/65 px-1.5 font-mono text-[10px] leading-none text-ink-muted tabular-nums"
          title="Data wycieczki"
        >
          <Calendar size={9} />
          <span>{formatTripDate(item.trip_date)}</span>
        </span>
      {/if}
      {#if photoCount > 0}
        <span
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 font-mono text-[10px] leading-none font-medium text-info tabular-nums"
          title="Zdjęcia w dzienniku trasy"
        >
          <Camera size={9} />
          <span>{photoCount}</span>
        </span>
      {/if}
      {#if item.access_role !== "owner"}
        <span
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 text-[10px] leading-none font-medium text-info"
          title={item.access_role === "editor"
            ? "Wspólna trasa: edycja i druk"
            : "Udostępniona trasa: podgląd i druk"}
        >
          <Users size={9} />
          <span>
            {item.owner_display_name || item.owner_username}
            {item.access_role === "viewer" ? " · podgląd" : ""}
          </span>
        </span>
      {:else if item.shared_with_count > 0}
        <Chip
          tone="info"
          size="xs"
          onclick={onOpenShare}
          title="Zarządzaj udostępnieniem"
        >
          <Users size={9} />
          <span>Wspólna ({item.shared_with_count})</span>
        </Chip>
      {/if}
      {#if (item.print_count ?? 0) > 0}
        <Chip
          tone="success"
          size="xs"
          onclick={onOpenDetails}
          title="Otwórz dziennik wydruków"
        >
          <Printer size={10} />
          <span>
            Wydrukowano{item.print_count > 1 ? ` ×${item.print_count}` : ""}
          </span>
        </Chip>
      {/if}
      {#if item.planned_for_print}
        {#if item.access_role !== "viewer"}
          <Chip
            tone="warning"
            size="xs"
            onclick={() => void routeState.togglePlannedForPrint(item.id)}
            title="Odznacz „Do wydruku”"
          >
            <span>Do wydruku</span>
          </Chip>
        {:else}
          <span
            class="inline-flex h-5 items-center gap-1 rounded-sm border border-warning/35 bg-warning-soft px-1.5 text-[10px] leading-none font-medium text-warning"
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
      {#each (item.tags ?? []).slice(0, 3) as tag (tag)}
        <Chip
          size="xs"
          active={routeState.selectedTagFilter === tag}
          onclick={() =>
            (routeState.selectedTagFilter =
              routeState.selectedTagFilter === tag ? null : tag)}
        >
          {tag}
        </Chip>
      {/each}
      {#if (item.tags?.length ?? 0) > 3}
        <span class="text-[10px] text-ink-muted">
          +{(item.tags?.length ?? 0) - 3}
        </span>
      {/if}
    </div>
  {/if}
</li>
