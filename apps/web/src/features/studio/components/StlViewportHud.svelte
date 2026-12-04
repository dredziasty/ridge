<script lang="ts">
  import {
    AlertCircle,
    AlertTriangle,
    CheckCircle2,
    Focus,
    Grid3x3,
    Info,
    Maximize2,
    Mountain,
    Ruler,
    Scissors,
  } from "@lucide/svelte";
  import { Badge, Button, SliderField } from "@/shared/ui";
  import { evaluateDfmAlerts, type DfmAlert } from "../engine/dfm";
  import type { PreviewHudStats } from "../engine/scene";
  import {
    BUILD_PLATE_PRESETS,
    type BuildPlatePresetId,
    type ClipAxis,
  } from "../engine/sceneOverlays";
  import {
    estimatePlaFilament,
    type DemSourceUsed,
  } from "../model/studioTypes";

  let {
    stats,
    grooveFloorMm,
    demSourceUsed = null,
    explodeMm = $bindable(0),
    wireframe = $bindable(false),
    measureMode = $bindable(false),
    showDimensions = $bindable(false),
    measurementsCount = 0,
    clipAxis = "off",
    buildPlate = "256",
    fitsBuildPlate = true,
    onResetCamera,
    onToggleClip,
  }: {
    stats: PreviewHudStats | null;
    grooveFloorMm: number;
    demSourceUsed?: DemSourceUsed | null;
    explodeMm: number;
    wireframe: boolean;
    measureMode: boolean;
    showDimensions: boolean;
    measurementsCount?: number;
    clipAxis?: ClipAxis;
    buildPlate?: BuildPlatePresetId;
    fitsBuildPlate?: boolean;
    onResetCamera: () => void;
    onToggleClip: () => void;
  } = $props();

  let filament = $derived(
    stats
      ? estimatePlaFilament(stats.baseVolumeMm3, stats.insertVolumeMm3)
      : null,
  );

  let plateLabel = $derived(
    BUILD_PLATE_PRESETS.find((p) => p.id === buildPlate)?.label ?? "",
  );

  let dfmAlerts = $derived(evaluateDfmAlerts(stats?.dfm));
  let activeAlertId = $state<string | null>(null);
  let activeAlert = $derived<DfmAlert | null>(
    dfmAlerts.find((a) => a.id === activeAlertId) ?? null,
  );

  function alertTone(severity: DfmAlert["severity"]): "danger" | "warning" | "info" {
    if (severity === "error") return "danger";
    if (severity === "warning") return "warning";
    return "info";
  }

  let demBadge = $derived.by(() => {
    if (demSourceUsed === "gugik") {
      return {
        label: "GUGiK 1 m",
        tone: "accent" as const,
        title: "Wysokorozdzielczy NMT 1 m (GUGiK Geoportal)",
      };
    }
    if (demSourceUsed === "hybrid") {
      return {
        label: "GUGiK + Terrarium",
        tone: "info" as const,
        title:
          "Trasa przygraniczna: GUGiK NMT 1 m w Polsce + AWS Terrarium poza granicą",
      };
    }
    if (demSourceUsed === "terrarium") {
      return {
        label: "Terrarium",
        tone: "neutral" as const,
        title: "Globalny model wysokościowy AWS Terrarium (~25–30 m)",
      };
    }
    return null;
  });

  function toggleAlert(id: string) {
    activeAlertId = activeAlertId === id ? null : id;
  }
</script>

{#if stats}
  <div
    class="pointer-events-none absolute top-3 left-3 z-10 flex max-w-[360px] flex-col gap-1.5"
  >
    <div
      class="flex flex-col gap-1 rounded-md border border-line bg-glass px-3 py-2 text-xs shadow-panel backdrop-blur-md"
    >
      <div class="flex flex-wrap items-center gap-2">
        <span class="font-mono font-semibold text-ink tabular-nums">
          {stats.widthMm.toFixed(1)} × {stats.depthMm.toFixed(1)} × {stats.heightMm.toFixed(
            1,
          )} mm
        </span>
        {#if !fitsBuildPlate && buildPlate !== "none"}
          <Badge tone="danger">
            <AlertTriangle size={11} />
            <span>Poza stołem {plateLabel}</span>
          </Badge>
        {/if}
        {#if dfmAlerts.length === 0}
          <Badge tone="success">
            <CheckCircle2 size={11} />
            <span>DFM OK</span>
          </Badge>
        {/if}
        {#if demBadge}
          <span class="pointer-events-auto" title={demBadge.title}>
            <Badge tone={demBadge.tone}>
              <Mountain size={11} />
              <span>{demBadge.label}</span>
            </Badge>
          </span>
        {/if}
      </div>
      <div class="font-mono text-[11px] text-ink-secondary tabular-nums">
        Wkładka: {stats.insertHeightMm.toFixed(1)} mm · dno rowka: {grooveFloorMm.toFixed(
          1,
        )} mm
      </div>
      {#if filament}
        <div
          class="font-mono text-[11px] text-ink-secondary tabular-nums"
          title="Przybliżone zużycie PLA (baza ~20% infill + ścianki, wkładka pełna)"
        >
          Filament PLA: ~{filament.totalGrams.toFixed(0)} g (baza {filament.baseGrams.toFixed(
            0,
          )} g + trasa {filament.insertGrams.toFixed(1)} g)
        </div>
      {/if}
      <div class="font-mono text-[11px] text-ink-muted tabular-nums">
        {Math.round(stats.minElevationM)}–{Math.round(stats.maxElevationM)} m n.p.m.
        ·
        {stats.totalTriangles.toLocaleString("pl-PL")} trójk. ({stats.elapsedMs.toFixed(
          0,
        )} ms)
      </div>
    </div>

    {#if dfmAlerts.length > 0}
      <div
        class="pointer-events-auto flex flex-col gap-1.5 rounded-md border border-line bg-glass px-2.5 py-2 text-xs shadow-panel backdrop-blur-md"
      >
        <div class="flex flex-wrap items-center gap-1.5">
          {#each dfmAlerts as alert (alert.id)}
            <button
              type="button"
              onclick={() => toggleAlert(alert.id)}
              aria-expanded={activeAlertId === alert.id}
              class={[
                "cursor-pointer rounded-full transition-transform hover:scale-[1.02] focus:outline-none",
                activeAlertId === alert.id && "ring-1 ring-ink/40",
              ]}
            >
              <Badge tone={alertTone(alert.severity)}>
                {#if alert.severity === "error"}
                  <AlertCircle size={11} />
                {:else if alert.severity === "warning"}
                  <AlertTriangle size={11} />
                {:else}
                  <Info size={11} />
                {/if}
                <span>{alert.badge}</span>
              </Badge>
            </button>
          {/each}
        </div>

        {#if activeAlert}
          <div
            class="flex flex-col gap-1 border-t border-line-subtle pt-1.5 text-[11px] leading-snug"
          >
            <p class="m-0 text-ink-secondary">{activeAlert.detail}</p>
            <p class="m-0 text-ink">
              <span class="font-semibold text-accent">Wskazówka:</span>
              {activeAlert.fixHint}
            </p>
          </div>
        {/if}
      </div>
    {/if}
  </div>
{/if}

<div
  class="absolute bottom-3 left-3 z-20 flex flex-wrap items-center gap-1.5 rounded-md border border-line bg-glass px-2.5 py-1.5 shadow-panel backdrop-blur-md"
>
  <SliderField
    label="Rozsuń"
    bind:value={explodeMm}
    min={0}
    max={35}
    step={0.5}
    inputStep={0.5}
    precision={1}
    unit="mm"
    layout="inline"
  />

  <div class="h-4 w-px bg-line-subtle"></div>

  <Button
    size="sm"
    variant="ghost"
    active={measureMode}
    onclick={() => (measureMode = !measureMode)}
    title="Miarka 3D punkt-punkt i sonda wysokości (M)"
  >
    <Ruler size={14} />
    <span>Miarka</span>
    {#if measurementsCount > 0}
      <span
        class="rounded-full bg-accent-soft px-1.5 py-0.5 font-mono text-[10px] leading-none text-accent"
      >
        {measurementsCount}
      </span>
    {/if}
  </Button>

  <Button
    size="sm"
    variant="ghost"
    active={showDimensions}
    onclick={() => (showDimensions = !showDimensions)}
    title="Pokaż / ukryj linie wymiarowe gabarytów 3D (D)"
  >
    <Maximize2 size={13} />
    <span>Wymiary</span>
  </Button>

  <Button
    size="sm"
    variant="ghost"
    active={clipAxis !== "off"}
    onclick={onToggleClip}
    title="Płaszczyzna przekroju Z / X / Y (C)"
  >
    <Scissors size={13} />
    <span>Przekrój{clipAxis !== "off" ? ` ${clipAxis.toUpperCase()}` : ""}</span>
  </Button>

  <div class="h-4 w-px bg-line-subtle"></div>

  <Button
    size="sm"
    variant="ghost"
    active={wireframe}
    onclick={() => (wireframe = !wireframe)}
    title="Pokaż / ukryj siatkę trójkątów"
  >
    <Grid3x3 size={14} />
    <span class="hidden sm:inline">Siatka</span>
  </Button>

  <Button
    size="sm"
    variant="ghost"
    onclick={onResetCamera}
    title="Wyśrodkuj kamerę (0)"
  >
    <Focus size={14} />
    <span class="hidden sm:inline">Reset</span>
  </Button>
</div>

<div
  class="pointer-events-none absolute right-3 bottom-3 z-10 hidden rounded-sm bg-canvas/70 px-2.5 py-1 text-[11px] text-ink-muted xl:block"
>
  LPM obrót · PPM przesuwanie · 0–4 rzuty · O orto · M miarka · D wymiary
</div>
