<script lang="ts">
  import {
    Circle,
    Hexagon,
    RectangleHorizontal,
    Square,
    Wand2,
  } from "@lucide/svelte";
  import {
    Badge,
    Button,
    SegmentedControl,
    SliderField,
    Switch,
  } from "@/shared/ui";
  import type {
    BaseShape,
    DemSourceMode,
    DemSourceUsed,
    InlayOptions,
    RoutePlace,
  } from "../../model/studioTypes";
  import StlCropMiniMap from "../StlCropMiniMap.svelte";

  let {
    inlayOptions = $bindable(),
    demSource = $bindable<DemSourceMode>("auto"),
    demSourceUsed = null,
    routeCoords = [],
    routePlaces = [],
    selectedPeakIds,
    onSliderDragChange,
    onAutoRotate,
    onTogglePeakMarker,
  }: {
    inlayOptions: InlayOptions;
    demSource: DemSourceMode;
    demSourceUsed?: DemSourceUsed | null;
    routeCoords?: [number, number][];
    routePlaces?: RoutePlace[];
    selectedPeakIds: Set<string>;
    onSliderDragChange?: (dragging: boolean) => void;
    onAutoRotate: () => void;
    onTogglePeakMarker: (place: RoutePlace) => void;
  } = $props();

  const demSourceOptions: readonly { value: DemSourceMode; label: string }[] = [
    { value: "auto", label: "Auto (GUGiK 1 m)" },
    { value: "terrarium", label: "Terrarium (~25 m)" },
  ];

  const shapeOptions: readonly { value: BaseShape; label: string }[] = [
    { value: "rectangle", label: "Prostokąt" },
    { value: "rounded_rect", label: "Zaokrągl." },
    { value: "circle", label: "Koło" },
    { value: "hexagon", label: "Heksagon" },
  ];

  let isForcedSquare = $derived(
    inlayOptions.shape === "circle" || inlayOptions.shape === "hexagon",
  );
</script>

<section class="flex flex-col gap-3">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Kształt podstawy
  </span>
  <div class="grid grid-cols-2 gap-1.5">
    {#each shapeOptions as opt (opt.value)}
      <Button
        size="sm"
        variant="secondary"
        active={inlayOptions.shape === opt.value}
        onclick={() => (inlayOptions.shape = opt.value)}
      >
        {#if opt.value === "rectangle"}
          <RectangleHorizontal size={13} />
        {:else if opt.value === "rounded_rect"}
          <Square size={13} />
        {:else if opt.value === "circle"}
          <Circle size={13} />
        {:else}
          <Hexagon size={13} />
        {/if}
        <span>{opt.label}</span>
      </Button>
    {/each}
  </div>

  {#if inlayOptions.shape === "rounded_rect"}
    <SliderField
      label="Promień rogów"
      bind:value={inlayOptions.corner_radius_mm}
      min={2}
      max={28}
      step={1}
      inputStep={0.5}
      precision={0}
      unit="mm"
      onDragChange={onSliderDragChange}
    />
  {/if}
</section>

<section class="flex flex-col gap-4 border-t border-line-subtle pt-4">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Wymiary i proporcje
  </span>

  <SliderField
    label="Dłuższy bok"
    bind:value={inlayOptions.size_mm}
    min={50}
    max={220}
    step={5}
    inputStep={1}
    precision={0}
    unit="mm"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Grubość podstawy"
    bind:value={inlayOptions.base_mm}
    min={3.5}
    max={20}
    step={0.5}
    inputStep={0.1}
    precision={1}
    unit="mm"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Skala wysokości (Z)"
    bind:value={inlayOptions.z_scale}
    min={0.5}
    max={5}
    step={0.1}
    inputStep={0.05}
    precision={1}
    unit="×"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Margines wokół trasy"
    bind:value={inlayOptions.margin_pct}
    min={5}
    max={60}
    step={1}
    inputStep={1}
    precision={0}
    unit="%"
    onDragChange={onSliderDragChange}
  />
</section>

<section class="flex flex-col gap-3.5 border-t border-line-subtle pt-4">
  <div class="flex items-center justify-between gap-2">
    <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
      Kadrowanie i obrót
    </span>
    <Button
      size="sm"
      variant="ghost"
      onclick={onAutoRotate}
      title="Automatycznie obróć kadr wzdłuż głównej osi trasy"
      class="h-6 px-2 text-[11px]"
    >
      <Wand2 size={12} />
      <span>Auto-kąt</span>
    </Button>
  </div>

  <StlCropMiniMap
    {routeCoords}
    crop={{
      marginPct: inlayOptions.margin_pct,
      rotationDeg: inlayOptions.rotation_deg,
      offsetXPct: inlayOptions.offset_x_pct,
      offsetYPct: inlayOptions.offset_y_pct,
      squareCrop: isForcedSquare ? true : inlayOptions.square_crop,
    }}
    shape={inlayOptions.shape}
    cornerRadiusMm={inlayOptions.corner_radius_mm}
    sizeMm={inlayOptions.size_mm}
    {routePlaces}
    {selectedPeakIds}
    {onTogglePeakMarker}
  />

  <SliderField
    label="Obrót kadru"
    bind:value={inlayOptions.rotation_deg}
    min={-180}
    max={180}
    step={5}
    inputStep={1}
    precision={0}
    unit="°"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Przesunięcie X"
    bind:value={inlayOptions.offset_x_pct}
    min={-30}
    max={30}
    step={2}
    inputStep={1}
    precision={0}
    unit="%"
    showSign
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Przesunięcie Y"
    bind:value={inlayOptions.offset_y_pct}
    min={-30}
    max={30}
    step={2}
    inputStep={1}
    precision={0}
    unit="%"
    showSign
    onDragChange={onSliderDragChange}
  />

  <Switch
    label="Kadr kwadratowy (1:1)"
    description={isForcedSquare
      ? "Wymagany dla Koła i Heksagonu"
      : "Równe boki podstawy"}
    checked={isForcedSquare ? true : inlayOptions.square_crop}
    disabled={isForcedSquare}
    onchange={(next) => (inlayOptions.square_crop = next)}
  />
</section>

<section class="flex flex-col gap-2.5 border-t border-line-subtle pt-4">
  <div class="flex items-center justify-between gap-2">
    <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
      Dane wysokościowe (DEM)
    </span>
    {#if demSourceUsed === "gugik"}
      <Badge tone="accent">GUGiK 1 m</Badge>
    {:else if demSourceUsed === "hybrid"}
      <Badge tone="info">GUGiK + Terrarium</Badge>
    {:else if demSourceUsed === "terrarium"}
      <Badge tone="neutral">Terrarium</Badge>
    {/if}
  </div>
  <SegmentedControl
    bind:value={demSource}
    options={demSourceOptions}
    size="sm"
  />
  <p class="m-0 text-[11px] leading-snug text-ink-muted">
    Auto używa LIDAR-owego NMT 1 m (GUGiK) w Polsce z automatycznym
    uzupełnieniem z Terrarium na granicach i za granicą.
  </p>
</section>
