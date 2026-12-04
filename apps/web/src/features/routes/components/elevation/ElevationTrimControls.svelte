<script lang="ts">
  import { routeState } from "../../state/routes.svelte";

  let {
    trimRange,
    totalDistM,
  }: {
    trimRange: [number, number];
    totalDistM: number;
  } = $props();

  function updateTrimInput(which: "start" | "end", kmRaw: string) {
    const km = Number(kmRaw.replace(",", "."));
    if (!Number.isFinite(km)) return;
    const m = km * 1000;
    if (which === "start") {
      routeState.setTrimRange(m, trimRange[1]);
    } else {
      routeState.setTrimRange(trimRange[0], m);
    }
  }
</script>

<div
  class="flex flex-wrap items-center justify-between gap-3 border-t border-line-subtle bg-surface/65 px-3 py-2 text-[11px]"
>
  <div class="flex flex-1 items-center gap-2 min-w-[180px]">
    <span class="shrink-0 font-medium text-emerald-400">Start</span>
    <input
      type="range"
      min={0}
      max={totalDistM}
      step={Math.max(10, Math.round(totalDistM / 500))}
      value={trimRange[0]}
      oninput={(e) =>
        routeState.setTrimRange(
          Number((e.currentTarget as HTMLInputElement).value),
          trimRange[1],
        )}
      class="h-1.5 flex-1 accent-emerald-500 cursor-pointer"
    />
    <input
      type="number"
      step="0.05"
      min="0"
      max={(totalDistM / 1000).toFixed(2)}
      value={(trimRange[0] / 1000).toFixed(2)}
      onchange={(e) =>
        updateTrimInput("start", (e.currentTarget as HTMLInputElement).value)}
      class="h-6 w-16 rounded-sm border border-line bg-elevated px-1.5 text-right font-mono text-[11px] text-ink outline-none focus:border-accent tabular-nums"
    />
    <span class="text-ink-muted">km</span>
  </div>

  <div class="flex flex-1 items-center gap-2 min-w-[180px]">
    <span class="shrink-0 font-medium text-accent">Koniec</span>
    <input
      type="range"
      min={0}
      max={totalDistM}
      step={Math.max(10, Math.round(totalDistM / 500))}
      value={trimRange[1]}
      oninput={(e) =>
        routeState.setTrimRange(
          trimRange[0],
          Number((e.currentTarget as HTMLInputElement).value),
        )}
      class="h-1.5 flex-1 accent-accent cursor-pointer"
    />
    <input
      type="number"
      step="0.05"
      min="0"
      max={(totalDistM / 1000).toFixed(2)}
      value={(trimRange[1] / 1000).toFixed(2)}
      onchange={(e) =>
        updateTrimInput("end", (e.currentTarget as HTMLInputElement).value)}
      class="h-6 w-16 rounded-sm border border-line bg-elevated px-1.5 text-right font-mono text-[11px] text-ink outline-none focus:border-accent tabular-nums"
    />
    <span class="text-ink-muted">km</span>
  </div>
</div>
