<script lang="ts">
  import { Ruler, Trash2, X } from "@lucide/svelte";
  import type {
    MeasurementSummary,
    ProbeReadout,
    ProjectedLabel,
  } from "../engine/sceneOverlays";

  let {
    labels,
    probe,
    measureMode,
    hasPendingPoint,
    measurements,
    onRemoveMeasurement,
    onClearMeasurements,
    onCloseMeasureMode,
  }: {
    labels: ProjectedLabel[];
    probe: ProbeReadout | null;
    measureMode: boolean;
    hasPendingPoint: boolean;
    measurements: MeasurementSummary[];
    onRemoveMeasurement: (id: number) => void;
    onClearMeasurements: () => void;
    onCloseMeasureMode: () => void;
  } = $props();
</script>

<!-- 3D -> 2D projected dimension & measurement badges -->
<div class="pointer-events-none absolute inset-0 z-10 overflow-hidden">
  {#each labels as lbl (lbl.id)}
    {#if lbl.visible}
      <div
        style={`transform: translate(-50%, -50%) translate3d(${lbl.x}px, ${lbl.y}px, 0);`}
        class={[
          "absolute top-0 left-0 inline-flex items-center gap-1 rounded-sm border px-1.5 py-0.5 font-mono text-[11px] leading-none shadow-panel whitespace-nowrap tabular-nums",
          lbl.kind === "measurement"
            ? "border-accent/60 bg-surface/95 font-semibold text-ink"
            : lbl.kind === "draft"
              ? "border-sky-400/60 bg-surface/95 font-semibold text-sky-300"
              : "border-line bg-canvas/85 text-ink-secondary",
        ]}
      >
        {#if lbl.subtext && lbl.kind === "dimension"}
          <span class="text-[10px] font-semibold text-ink-muted">
            {lbl.subtext}
          </span>
        {/if}
        <span>{lbl.text}</span>
        {#if lbl.subtext && lbl.kind === "measurement"}
          <span class="text-[10px] text-ink-muted">({lbl.subtext})</span>
        {/if}
      </div>
    {/if}
  {/each}

  <!-- Live surface probe tooltip near cursor in measure mode -->
  {#if measureMode && probe}
    <div
      style={`transform: translate3d(${probe.screenX + 14}px, ${Math.max(12, probe.screenY - 38)}px, 0);`}
      class="absolute top-0 left-0 flex flex-col gap-0.5 rounded-sm border border-sky-400/45 bg-surface/95 px-2 py-1 font-mono text-[10px] text-ink shadow-panel whitespace-nowrap tabular-nums"
    >
      <div class="flex items-center gap-2">
        <span class="font-semibold text-sky-300">
          Z {probe.zMm.toFixed(1)} mm
        </span>
        <span class="text-ink-muted">w. {probe.layerAt02}</span>
        {#if probe.elevationM !== null}
          <span class="text-ink-secondary">
            ~{Math.round(probe.elevationM)} m n.p.m.
          </span>
        {/if}
      </div>
      <div class="text-ink-muted">
        X {probe.xMm.toFixed(1)} · Y {probe.yMm.toFixed(1)} mm
      </div>
    </div>
  {/if}
</div>

<!-- Measurement inspector card (shown while measure mode is active or measurements exist) -->
{#if measureMode || measurements.length > 0}
  <div
    class="pointer-events-auto absolute right-3 bottom-12 z-20 flex w-72 max-w-[calc(100vw-24px)] flex-col overflow-hidden rounded-md border border-line bg-glass shadow-popover backdrop-blur-md"
  >
    <header
      class="flex items-center justify-between gap-2 border-b border-line-subtle px-3 py-2"
    >
      <div class="flex items-center gap-1.5 text-xs font-semibold text-ink">
        <Ruler size={14} class="text-accent" />
        <span>Pomiary ({measurements.length})</span>
      </div>

      <div class="flex items-center gap-1">
        {#if measurements.length > 0}
          <button
            type="button"
            onclick={onClearMeasurements}
            title="Wyczyść wszystkie pomiary"
            class="inline-flex h-6 items-center gap-1 rounded-sm px-1.5 text-[11px] text-ink-muted hover:bg-danger-soft hover:text-danger cursor-pointer"
          >
            <Trash2 size={12} />
            <span>Wyczyść</span>
          </button>
        {/if}
        {#if measureMode}
          <button
            type="button"
            onclick={onCloseMeasureMode}
            title="Zakończ tryb miarki (Esc)"
            aria-label="Zakończ tryb miarki"
            class="flex h-6 w-6 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
          >
            <X size={13} />
          </button>
        {/if}
      </div>
    </header>

    {#if measureMode}
      <div
        class="border-b border-line-subtle bg-accent-soft/35 px-3 py-1.5 text-[11px] leading-snug text-ink-secondary"
      >
        {#if hasPendingPoint}
          Kliknij <strong class="text-ink">2. punkt</strong> na modelu, aby zamknąć
          pomiar · <span class="text-ink-muted">Esc anuluje</span>
        {:else}
          Kliknij <strong class="text-ink">2 punkty</strong> na powierzchni bryły
          (przeciąganie LPM nadal obraca kamerę).
        {/if}
      </div>
    {/if}

    {#if measurements.length > 0}
      <ul
        class="m-0 flex max-h-48 list-none flex-col divide-y divide-line-subtle overflow-y-auto p-0"
      >
        {#each measurements as m, idx (m.id)}
          <li class="flex items-start justify-between gap-2 px-3 py-2">
            <div class="flex min-w-0 flex-col gap-0.5">
              <div class="flex items-baseline gap-2">
                <span class="font-mono text-[10px] text-ink-muted">
                  #{idx + 1}
                </span>
                <strong class="font-mono text-xs font-semibold text-ink tabular-nums">
                  {m.distanceMm.toFixed(2)} mm
                </strong>
                {#if m.dzMm > 0.1}
                  <span class="font-mono text-[10px] text-accent tabular-nums">
                    {m.slopeDeg.toFixed(1)}°
                  </span>
                {/if}
              </div>
              <div class="font-mono text-[10px] text-ink-muted tabular-nums">
                ΔXY {m.planarMm.toFixed(1)} · ΔZ {m.dzMm.toFixed(1)} mm (ΔX {m.dxMm.toFixed(
                  1,
                )}, ΔY {m.dyMm.toFixed(1)})
              </div>
            </div>

            <button
              type="button"
              onclick={() => onRemoveMeasurement(m.id)}
              title="Usuń pomiar"
              aria-label={`Usuń pomiar #${idx + 1}`}
              class="flex h-6 w-6 shrink-0 items-center justify-center rounded-sm text-ink-muted hover:bg-danger-soft hover:text-danger cursor-pointer"
            >
              <X size={12} />
            </button>
          </li>
        {/each}
      </ul>
    {/if}
  </div>
{/if}
