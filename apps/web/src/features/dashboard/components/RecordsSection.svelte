<script lang="ts">
  import {
    ArrowUpRight,
    Flame,
    Mountain,
    Route,
    TrendingUp,
    Trophy,
  } from "@lucide/svelte";
  import {
    formatInteger,
    formatKm,
    formatMeters,
    formatPolishDate,
    formatSignedAscent,
  } from "../model/dashboardFormat";
  import type { RouteRecord, RouteRecords } from "../model/dashboardTypes";

  let {
    records,
    openingRouteId = null,
    onOpenRoute,
  }: {
    records: RouteRecords;
    openingRouteId?: string | null;
    onOpenRoute: (routeId: string) => void;
  } = $props();

  type RecordKind = "longest" | "ascent" | "elevation" | "steepest";

  interface RecordCardItem {
    id: RecordKind;
    label: string;
    record: RouteRecord | null;
    formattedValue: string;
    tripDate: string | null;
  }

  let items = $derived<RecordCardItem[]>([
    {
      id: "longest",
      label: "Najdłuższa trasa",
      record: records.longest_distance,
      formattedValue: records.longest_distance
        ? formatKm(records.longest_distance.value)
        : "—",
      tripDate: formatPolishDate(records.longest_distance?.trip_date ?? null),
    },
    {
      id: "ascent",
      label: "Największe podejście",
      record: records.biggest_ascent,
      formattedValue: records.biggest_ascent
        ? formatSignedAscent(records.biggest_ascent.value)
        : "—",
      tripDate: formatPolishDate(records.biggest_ascent?.trip_date ?? null),
    },
    {
      id: "elevation",
      label: "Najwyższy punkt",
      record: records.highest_elevation,
      formattedValue: records.highest_elevation
        ? `${formatMeters(records.highest_elevation.value)} n.p.m.`
        : "—",
      tripDate: formatPolishDate(records.highest_elevation?.trip_date ?? null),
    },
    {
      id: "steepest",
      label: "Największa stromość",
      record: records.steepest_climb,
      formattedValue: records.steepest_climb
        ? `${formatInteger(records.steepest_climb.value)} m/km`
        : "—",
      tripDate: formatPolishDate(records.steepest_climb?.trip_date ?? null),
    },
  ]);
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center gap-2">
    <Trophy size={17} class="text-accent" />
    <h2 class="m-0 text-base font-semibold text-ink">Rekordy</h2>
  </div>

  <div class="grid grid-cols-1 gap-2.5 sm:grid-cols-2">
    {#each items as item (item.id)}
      {#if item.record}
        {@const rec = item.record}
        {@const isOpening = openingRouteId === rec.route_id}
        <button
          type="button"
          onclick={() => onOpenRoute(rec.route_id)}
          disabled={openingRouteId !== null}
          class="group flex flex-col gap-2 rounded-md border border-line-subtle bg-elevated/55 p-3.5 text-left transition-colors hover:border-accent/50 hover:bg-elevated cursor-pointer disabled:opacity-60"
        >
          <div class="flex items-center justify-between gap-2">
            <span
              class="inline-flex items-center gap-1.5 text-[11px] font-medium uppercase tracking-wider text-ink-muted"
            >
              {#if item.id === "longest"}
                <Route size={12} class="text-accent" />
              {:else if item.id === "ascent"}
                <TrendingUp size={12} class="text-accent" />
              {:else if item.id === "elevation"}
                <Mountain size={12} class="text-accent" />
              {:else}
                <Flame size={12} class="text-accent" />
              {/if}
              {item.label}
            </span>
            <ArrowUpRight
              size={14}
              class="shrink-0 text-ink-muted transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-accent"
            />
          </div>

          <strong class="font-mono text-lg font-semibold text-ink tabular-nums">
            {item.formattedValue}
          </strong>

          <div class="flex flex-col gap-0.5">
            <span
              class="truncate text-xs font-medium text-ink group-hover:text-accent"
              title={rec.route_name}
            >
              {isOpening ? "Otwieranie..." : rec.route_name}
            </span>
            {#if item.tripDate}
              <span
                class="font-mono text-[11px] text-ink-muted tabular-nums"
              >
                {item.tripDate}
              </span>
            {/if}
          </div>
        </button>
      {:else}
        <div
          class="flex flex-col gap-2 rounded-md border border-line-subtle bg-elevated/30 p-3.5"
        >
          <span
            class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
          >
            {item.label}
          </span>
          <strong class="font-mono text-lg font-semibold text-ink-muted">
            —
          </strong>
        </div>
      {/if}
    {/each}
  </div>
</section>
