<script lang="ts">
  import { Award, Compass, Route, TrendingUp } from "@lucide/svelte";
  import {
    formatEffortDuration,
    formatInteger,
    formatKm,
    formatSignedAscent,
    formatSignedDescent,
  } from "../model/dashboardFormat";
  import type { StatsScope, StatsTotals } from "../model/dashboardTypes";

  let {
    totals,
    scope,
  }: {
    totals: StatsTotals;
    scope: StatsScope;
  } = $props();

  let tripsSublabel = $derived(
    scope === "all" && totals.shared_count > 0
      ? `${formatInteger(totals.owned_count)} własnych · ${formatInteger(totals.shared_count)} udostępnionych`
      : null,
  );

  let distanceSublabel = $derived(
    totals.trip_count > 1 ? `śr. ${formatKm(totals.avg_distance_km)}` : null,
  );

  let ascentSublabel = $derived.by(() => {
    if (totals.avg_ascent_m === null) return null;
    const parts: string[] = [];
    if (totals.trip_count > 1) {
      parts.push(`śr. ${formatSignedAscent(totals.avg_ascent_m)}`);
    }
    if (totals.total_descent_m > 0) {
      parts.push(formatSignedDescent(totals.total_descent_m));
    }
    return parts.length > 0 ? parts.join(" · ") : null;
  });

  let gotSublabel = $derived(
    totals.total_estimated_minutes > 0
      ? `~${formatEffortDuration(totals.total_estimated_minutes)}`
      : null,
  );
</script>

<section
  aria-label="Podsumowanie statystyk wysiłku"
  class="grid grid-cols-2 gap-3 lg:grid-cols-4"
>
  <div
    class="flex flex-col gap-1.5 rounded-lg border border-line bg-surface p-4"
  >
    <div class="flex items-center justify-between gap-2">
      <span
        class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
      >
        Wycieczki
      </span>
      <Compass size={15} class="shrink-0 text-accent" />
    </div>
    <strong class="font-mono text-xl font-semibold text-ink tabular-nums">
      {formatInteger(totals.trip_count)}
    </strong>
    {#if tripsSublabel}
      <span class="truncate text-[11px] text-ink-muted" title={tripsSublabel}>
        {tripsSublabel}
      </span>
    {/if}
  </div>

  <div
    class="flex flex-col gap-1.5 rounded-lg border border-line bg-surface p-4"
  >
    <div class="flex items-center justify-between gap-2">
      <span
        class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
      >
        Dystans
      </span>
      <Route size={15} class="shrink-0 text-accent" />
    </div>
    <strong class="font-mono text-xl font-semibold text-ink tabular-nums">
      {formatKm(totals.total_distance_km)}
    </strong>
    {#if distanceSublabel}
      <span class="truncate text-[11px] text-ink-muted" title={distanceSublabel}>
        {distanceSublabel}
      </span>
    {/if}
  </div>

  <div
    class="flex flex-col gap-1.5 rounded-lg border border-line bg-surface p-4"
  >
    <div class="flex items-center justify-between gap-2">
      <span
        class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
      >
        Przewyższenie
      </span>
      <TrendingUp size={15} class="shrink-0 text-accent" />
    </div>
    <strong class="font-mono text-xl font-semibold text-ink tabular-nums">
      {formatSignedAscent(totals.total_ascent_m)}
    </strong>
    {#if ascentSublabel}
      <span class="truncate text-[11px] text-ink-muted" title={ascentSublabel}>
        {ascentSublabel}
      </span>
    {/if}
  </div>

  <div
    class="flex flex-col gap-1.5 rounded-lg border border-line bg-surface p-4"
  >
    <div class="flex items-center justify-between gap-2">
      <span
        class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
      >
        Wysiłek
      </span>
      <Award size={15} class="shrink-0 text-accent" />
    </div>
    <strong class="font-mono text-xl font-semibold text-ink tabular-nums">
      {formatInteger(totals.total_got_points)} pkt GOT
    </strong>
    {#if gotSublabel}
      <span class="truncate text-[11px] text-ink-muted" title={gotSublabel}>
        {gotSublabel}
      </span>
    {/if}
  </div>
</section>
