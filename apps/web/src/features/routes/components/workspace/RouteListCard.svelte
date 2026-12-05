<script lang="ts">
  import {
    Box,
    Calendar,
    Camera,
    Copy,
    Pencil,
    Printer,
    Share2,
    Trash2,
    Users,
    X,
  } from "@lucide/svelte";
  import { preloadRoute } from "@/shared/navigation";
  import { ActionMenu, type ActionMenuItem } from "@/shared/ui";
  import { mapState } from "@/features/map/state/map.svelte";
  import { formatTripDate } from "@/features/photos/model/photoTypes";
  import { photoState } from "@/features/photos/state/photos.svelte";
  import type { RouteSummary } from "../../api/routesApi";
  import { routeState } from "../../state/routes.svelte";
  import RouteThumbnail from "../RouteThumbnail.svelte";

  let {
    item,
    isActive,
    copying,
    onOpenStudio,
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
    onOpenDetails: () => void;
    onOpenShare: () => void;
    onRequestDelete: () => void;
    onRequestLeave: () => void;
    onCopyRoute: () => void;
  } = $props();

  let photoCount = $derived(photoState.countsByRouteId[item.id] ?? 0);

  let menuItems = $derived.by<ActionMenuItem[]>(() => {
    const items: ActionMenuItem[] = [
      {
        id: "details",
        label: "Tagi i dziennik wydruków",
        icon: Pencil,
        onclick: onOpenDetails,
      },
    ];
    if (item.access_role === "owner") {
      items.push({
        id: "share",
        label: "Udostępnij znajomym",
        icon: Share2,
        badge:
          item.shared_with_count > 0
            ? String(item.shared_with_count)
            : undefined,
        tone: item.shared_with_count > 0 ? "accent" : "default",
        onclick: onOpenShare,
      });
      items.push({
        id: "delete",
        label: "Usuń trasę",
        icon: Trash2,
        tone: "danger",
        separatorBefore: true,
        onclick: onRequestDelete,
      });
    } else {
      items.push({
        id: "copy",
        label: "Skopiuj do moich tras",
        icon: Copy,
        disabled: copying,
        onclick: onCopyRoute,
      });
      items.push({
        id: "leave",
        label: "Opuść udostępnioną trasę",
        icon: X,
        tone: "danger",
        separatorBefore: true,
        onclick: onRequestLeave,
      });
    }
    return items;
  });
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
    <button
      type="button"
      aria-pressed={isActive}
      title={isActive ? "Kliknij ponownie, aby odznaczyć trasę" : item.name}
      onclick={() => {
        mapState.isDrawing = false;
        if (isActive && !routeState.isEditingSaved) {
          routeState.clearRoute();
        } else {
          void routeState.loadSavedRoute(item.id);
        }
      }}
      class="flex min-w-0 flex-1 items-center gap-2.5 bg-transparent p-0 text-left cursor-pointer"
    >
      <RouteThumbnail path={item.thumbnail_path} active={isActive} />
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
    </button>

    <div class="flex shrink-0 items-center gap-0.5">
      <button
        type="button"
        title="Podgląd 3D i eksport"
        aria-label={`Otwórz ${item.name} w podglądzie 3D`}
        onclick={onOpenStudio}
        onpointerenter={() => void preloadRoute("/studio/:id")}
        class="flex h-7 w-7 shrink-0 items-center justify-center rounded-sm text-ink-muted hover:bg-hover hover:text-accent cursor-pointer"
      >
        <Box size={15} />
      </button>

      <ActionMenu
        items={menuItems}
        label={`Więcej akcji dla trasy ${item.name}`}
      />
    </div>
  </div>

  {#if item.access_role !== "owner" || item.shared_with_count > 0 || (item.tags?.length ?? 0) > 0 || item.planned_for_print || (item.print_count ?? 0) > 0 || photoCount > 0 || item.trip_date}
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
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-sky-500/35 bg-sky-500/15 px-1.5 font-mono text-[10px] leading-none font-medium text-sky-400 tabular-nums"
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
        <button
          type="button"
          onclick={onOpenShare}
          title="Zarządzaj udostępnieniem"
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-1.5 text-[10px] leading-none font-medium text-info hover:brightness-110 cursor-pointer"
        >
          <Users size={9} />
          <span>Wspólna ({item.shared_with_count})</span>
        </button>
      {/if}
      {#if (item.print_count ?? 0) > 0}
        <button
          type="button"
          onclick={onOpenDetails}
          title="Otwórz dziennik wydruków"
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-emerald-500/35 bg-emerald-500/15 px-1.5 text-[10px] leading-none font-medium text-emerald-400 hover:bg-emerald-500/25 cursor-pointer"
        >
          <Printer size={10} />
          <span>
            Wydrukowano{item.print_count > 1 ? ` ×${item.print_count}` : ""}
          </span>
        </button>
      {/if}
      {#if item.planned_for_print}
        <button
          type="button"
          onclick={() => void routeState.togglePlannedForPrint(item.id)}
          title="Kliknij, aby odznaczyć „Do wydruku”"
          class="inline-flex h-5 items-center gap-1 rounded-sm border border-amber-500/35 bg-amber-500/15 px-1.5 text-[10px] leading-none font-medium text-amber-300 hover:bg-amber-500/25 cursor-pointer"
        >
          <span>Do wydruku</span>
        </button>
      {/if}
      {#each (item.tags ?? []).slice(0, 3) as tag (tag)}
        <button
          type="button"
          onclick={() =>
            (routeState.selectedTagFilter =
              routeState.selectedTagFilter === tag ? null : tag)}
          class="inline-flex h-5 items-center rounded-sm border border-line-subtle bg-surface/65 px-1.5 text-[10px] leading-none text-ink-secondary hover:border-line hover:text-ink cursor-pointer"
        >
          {tag}
        </button>
      {/each}
      {#if (item.tags?.length ?? 0) > 3}
        <span class="text-[10px] text-ink-muted">
          +{(item.tags?.length ?? 0) - 3}
        </span>
      {/if}
    </div>
  {/if}
</li>
