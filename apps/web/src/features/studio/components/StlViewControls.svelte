<script lang="ts">
  import {
    AlertTriangle,
    Check,
    LoaderCircle,
    Scissors,
    SlidersHorizontal,
  } from "@lucide/svelte";
  import { Badge, Popover, SliderField } from "@/shared/ui";
  import {
    BUILD_PLATE_PRESETS,
    type BuildPlatePresetId,
    type CameraPreset,
    type CameraProjection,
    type ClipAxis,
    type ModelBoundsMm,
  } from "../engine/sceneOverlays";

  let {
    projection = $bindable<CameraProjection>("perspective"),
    buildPlate = $bindable<BuildPlatePresetId>("256"),
    fitsBuildPlate = true,
    clipAxis = $bindable<ClipAxis>("off"),
    clipPositionMm = $bindable(0),
    planOpen = $bindable(false),
    isLoadingDem = false,
    modelBounds,
    onSelectView,
    onChangeClipAxis,
  }: {
    projection: CameraProjection;
    buildPlate: BuildPlatePresetId;
    fitsBuildPlate: boolean;
    clipAxis: ClipAxis;
    clipPositionMm: number;
    planOpen: boolean;
    isLoadingDem?: boolean;
    modelBounds: ModelBoundsMm;
    onSelectView: (preset: CameraPreset) => void;
    onChangeClipAxis: (axis: ClipAxis) => void;
  } = $props();

  const viewPresets: readonly {
    id: CameraPreset;
    label: string;
    key: string;
    title: string;
  }[] = [
    { id: "iso", label: "Iso", key: "0", title: "Rzut izometryczny (0)" },
    { id: "top", label: "Góra", key: "1", title: "Plan z góry (1)" },
    {
      id: "bottom",
      label: "Spód",
      key: "2",
      title: "Widok od spodu — magnes i grawer (2)",
    },
    { id: "front", label: "Przód", key: "3", title: "Widok od frontu (3)" },
    { id: "side", label: "Bok", key: "4", title: "Profil boczny (4)" },
  ];

  const clipAxisOptions: readonly { value: ClipAxis; label: string }[] = [
    { value: "off", label: "Wył." },
    { value: "z", label: "Z" },
    { value: "x", label: "X" },
    { value: "y", label: "Y" },
  ];

  let clipMaxMm = $derived.by(() => {
    if (clipAxis === "z") return Math.max(1, modelBounds.heightMm);
    if (clipAxis === "x") return Math.max(1, modelBounds.widthMm);
    if (clipAxis === "y") return Math.max(1, modelBounds.depthMm);
    return 100;
  });

  function handleClipAxisChange(next: ClipAxis) {
    onChangeClipAxis(next);
  }
</script>

<div
  class="pointer-events-none absolute top-3 right-3 z-20 flex flex-col items-end gap-2"
>
  <!-- Row 1: Persp / Orto + Plan / Przekrój popover -->
  <div class="flex items-center gap-2">
    <div
      class="pointer-events-auto inline-flex items-center gap-0.5 rounded-md border border-line bg-glass p-0.5 shadow-panel backdrop-blur-md"
      title="Przełącz projekcję kamery (O)"
    >
      <button
        type="button"
        onclick={() => (projection = "perspective")}
        class={[
          "h-8 rounded-[5px] px-2.5 text-xs font-semibold transition-colors cursor-pointer",
          projection === "perspective"
            ? "bg-accent text-white shadow-xs"
            : "text-ink-muted hover:text-ink",
        ]}
      >
        Persp
      </button>
      <button
        type="button"
        onclick={() => (projection = "orthographic")}
        class={[
          "h-8 rounded-[5px] px-2.5 text-xs font-semibold transition-colors cursor-pointer",
          projection === "orthographic"
            ? "bg-accent text-white shadow-xs"
            : "text-ink-muted hover:text-ink",
        ]}
      >
        Orto
      </button>
    </div>

    <div class="pointer-events-auto">
      <Popover
        bind:open={planOpen}
        align="right"
        side="bottom"
        panelClass="w-72"
      >
        {#snippet trigger()}
          <button
            type="button"
            onclick={() => (planOpen = !planOpen)}
            aria-expanded={planOpen}
            class={[
              "inline-flex h-9 items-center gap-2 rounded-md border px-3 text-xs font-medium shadow-panel backdrop-blur-md transition-colors cursor-pointer",
              !fitsBuildPlate
                ? "border-danger/60 bg-danger-soft text-danger"
                : planOpen || clipAxis !== "off"
                  ? "border-accent/50 bg-accent-soft text-accent"
                  : "border-line bg-glass text-ink hover:bg-elevated",
            ]}
          >
            {#if !fitsBuildPlate}
              <AlertTriangle size={14} />
            {:else if clipAxis !== "off"}
              <Scissors size={14} />
            {:else}
              <SlidersHorizontal size={14} />
            {/if}
            <span>Plan i przekrój</span>
          </button>
        {/snippet}

        <div class="flex flex-col gap-3.5">
          <!-- Stół drukarki -->
          <div class="flex flex-col gap-2">
            <div class="flex items-center justify-between gap-2">
              <span
                class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
              >
                Stół drukarki
              </span>
              {#if buildPlate !== "none"}
                {#if fitsBuildPlate}
                  <Badge tone="success">
                    <Check size={11} />
                    <span>Mieści się</span>
                  </Badge>
                {:else}
                  <Badge tone="danger">
                    <AlertTriangle size={11} />
                    <span>Za duży!</span>
                  </Badge>
                {/if}
              {/if}
            </div>

            <div class="flex flex-col gap-1">
              {#each BUILD_PLATE_PRESETS as preset (preset.id)}
                {@const active = buildPlate === preset.id}
                <button
                  type="button"
                  onclick={() => (buildPlate = preset.id)}
                  class={[
                    "flex items-center justify-between rounded-sm border px-2.5 py-1.5 text-left text-xs transition-colors cursor-pointer",
                    active
                      ? "border-accent/50 bg-accent-soft/70 text-ink"
                      : "border-line-subtle bg-elevated/45 text-ink-secondary hover:bg-elevated hover:text-ink",
                  ]}
                >
                  <span class="font-mono font-medium tabular-nums">
                    {preset.label}
                  </span>
                  <span class="text-[11px] text-ink-muted">
                    {preset.subtitle}
                  </span>
                </button>
              {/each}
            </div>
          </div>

          <!-- Płaszczyzna przekroju -->
          <div class="flex flex-col gap-2.5 border-t border-line-subtle pt-3">
            <div class="flex items-center justify-between">
              <span
                class="inline-flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
              >
                <Scissors size={12} />
                <span>Przekrój modelu (C)</span>
              </span>
              {#if clipAxis === "z"}
                <span class="font-mono text-[10px] text-ink-muted tabular-nums">
                  w. ~{Math.max(1, Math.round(clipPositionMm / 0.2))}
                </span>
              {/if}
            </div>

            <div
              role="tablist"
              class="grid grid-cols-4 gap-0.5 rounded-sm border border-line-subtle bg-canvas/80 p-0.5"
            >
              {#each clipAxisOptions as opt (opt.value)}
                {@const active = clipAxis === opt.value}
                <button
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onclick={() => handleClipAxisChange(opt.value)}
                  class={[
                    "h-7 rounded-[5px] text-xs font-medium transition-colors cursor-pointer",
                    active
                      ? "border border-line bg-elevated text-ink shadow-xs"
                      : "border border-transparent text-ink-muted hover:text-ink",
                  ]}
                >
                  {opt.label}
                </button>
              {/each}
            </div>

            {#if clipAxis !== "off"}
              <SliderField
                label={clipAxis === "z"
                  ? "Wysokość przekroju (Z)"
                  : clipAxis === "x"
                    ? "Pozycja cięcia (X)"
                    : "Pozycja cięcia (Y)"}
                bind:value={clipPositionMm}
                min={0.5}
                max={Number(clipMaxMm.toFixed(1))}
                step={0.2}
                inputStep={0.1}
                precision={1}
                unit="mm"
                hint={clipAxis === "z"
                  ? "Podgląd warstw od stołu (z = 0) — idealny do sprawdzania ścianki nad magnesem"
                  : "Przekrój poprzeczny przez rowek wkładki, magnes i warstwy koloru 3MF"}
              />
            {/if}
          </div>
        </div>
      </Popover>
    </div>
  </div>

  <!-- Row 2: Quick orthographic / technical camera views -->
  <div
    class="pointer-events-auto inline-flex items-center gap-0.5 rounded-md border border-line bg-glass p-0.5 shadow-panel backdrop-blur-md"
  >
    {#each viewPresets as v (v.id)}
      <button
        type="button"
        onclick={() => onSelectView(v.id)}
        title={v.title}
        class="h-7 rounded-[5px] px-2 text-[11px] font-medium text-ink-secondary transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
      >
        {v.label}
      </button>
    {/each}
  </div>

  {#if isLoadingDem}
    <Badge tone="accent">
      <LoaderCircle size={12} class="animate-spin" />
      <span>Pobieranie terenu DEM...</span>
    </Badge>
  {/if}
</div>
