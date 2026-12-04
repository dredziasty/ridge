<script lang="ts">
  import { Flag, Home, Mountain } from "@lucide/svelte";
  import { formatDuration, type RouteLegStop } from "@/shared/geo/elevation";
  import { routeState } from "../../state/routes.svelte";

  let {
    routeLegs,
    onFocusPoi,
  }: {
    routeLegs: RouteLegStop[];
    onFocusPoi: (poi: { lon?: number; lat?: number }) => void;
  } = $props();
</script>

<div
  class="max-h-44 overflow-y-auto border-t border-line-subtle bg-surface/75 px-3 py-2"
>
  <table class="w-full border-collapse text-[11px]">
    <thead>
      <tr class="text-left text-[10px] uppercase tracking-wider text-ink-muted">
        <th class="pb-1 font-medium">Punkt</th>
        <th class="pb-1 text-right font-medium">Km</th>
        <th class="pb-1 text-right font-medium">Odcinek</th>
        <th class="pb-1 text-right font-medium">↗ / ↘</th>
        <th class="pb-1 text-right font-medium">Czas odc.</th>
        <th class="pb-1 text-right font-medium">Łącznie</th>
        <th class="hidden pb-1 text-right font-medium sm:table-cell">GOT</th>
      </tr>
    </thead>
    <tbody>
      {#each routeLegs as leg (leg.id)}
        <tr
          class={[
            "border-t border-line-subtle/60 transition-colors",
            leg.lon !== undefined ? "hover:bg-elevated/70 cursor-pointer" : "",
          ]}
          onmouseenter={() => {
            routeState.hoverDistanceM = leg.profileDistanceM;
            routeState.hoveredPoiId =
              leg.kind !== "start" && leg.kind !== "end" ? leg.id : null;
          }}
          onmouseleave={() => {
            routeState.hoveredPoiId = null;
          }}
          onclick={() => onFocusPoi(leg)}
        >
          <td class="py-1 pr-2">
            <span class="inline-flex items-center gap-1.5 font-medium text-ink">
              {#if leg.kind === "peak"}
                <Mountain size={11} class="shrink-0 text-amber-400" />
              {:else if leg.kind === "hut"}
                <Home size={11} class="shrink-0 text-sky-400" />
              {:else if leg.kind === "start" || leg.kind === "end"}
                <Flag
                  size={11}
                  class={leg.kind === "start"
                    ? "shrink-0 text-emerald-400"
                    : "shrink-0 text-accent"}
                />
              {:else}
                <span class="h-2 w-2 shrink-0 rotate-45 bg-violet-400"></span>
              {/if}
              <span class="truncate max-w-[160px]">{leg.name}</span>
              {#if leg.elevationM !== null}
                <span class="font-mono text-[10px] text-ink-muted tabular-nums">
                  {leg.elevationM} m
                </span>
              {/if}
            </span>
          </td>
          <td class="py-1 text-right font-mono text-ink-secondary tabular-nums">
            {(leg.profileDistanceM / 1000).toFixed(1)}
          </td>
          <td class="py-1 text-right font-mono text-ink-muted tabular-nums">
            {leg.legDistanceM > 0
              ? `+${(leg.legDistanceM / 1000).toFixed(1)} km`
              : "—"}
          </td>
          <td class="py-1 text-right font-mono text-ink-secondary tabular-nums">
            {#if leg.legDistanceM > 0}
              <span class="text-ink">↗{Math.round(leg.legAscentM)}</span>
              <span class="text-ink-muted">
                / ↘{Math.round(leg.legDescentM)}
              </span>
            {:else}
              —
            {/if}
          </td>
          <td class="py-1 text-right font-mono text-ink tabular-nums">
            {leg.legMinutes > 0 ? formatDuration(leg.legMinutes) : "—"}
          </td>
          <td class="py-1 text-right font-mono text-ink-secondary tabular-nums">
            {leg.cumulativeMinutes > 0
              ? formatDuration(leg.cumulativeMinutes)
              : "0 min"}
          </td>
          <td
            class="hidden py-1 text-right font-mono text-ink-muted tabular-nums sm:table-cell"
          >
            {leg.legGotPoints > 0 ? leg.legGotPoints : "—"}
          </td>
        </tr>
      {/each}
    </tbody>
  </table>
</div>
