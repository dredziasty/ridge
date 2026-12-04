<script lang="ts">
  import { Badge, ColorSwatches, SliderField, Switch } from "@/shared/ui";
  import type {
    ColorOptions,
    MaterialPalette,
    PrintMode,
  } from "../../model/studioTypes";

  let {
    mode,
    colorOptions = $bindable(),
    palette = $bindable(),
    baseColor = $bindable("#e6e1d6"),
    insertColor = $bindable("#ef4444"),
    showBase = $bindable(true),
    showInsert = $bindable(true),
    hasOsmWater,
    onSliderDragChange,
  }: {
    mode: PrintMode;
    colorOptions: ColorOptions;
    palette: MaterialPalette;
    baseColor: string;
    insertColor: string;
    showBase: boolean;
    showInsert: boolean;
    hasOsmWater: boolean;
    onSliderDragChange?: (dragging: boolean) => void;
  } = $props();

  const baseSwatches = [
    { label: "Kość słoniowa", value: "#e6e1d6" },
    { label: "Biały mat", value: "#f4f4f5" },
    { label: "Piaskowy", value: "#d6c3a5" },
    { label: "Zieleń leśna", value: "#52796f" },
    { label: "Grafit", value: "#333942" },
    { label: "Terakota", value: "#c26d4a" },
  ] as const;

  const insertSwatches = [
    { label: "Czerwony", value: "#ef4444" },
    { label: "Pomarańczowy", value: "#f97316" },
    { label: "Żółty", value: "#eab308" },
    { label: "Cyjan", value: "#06b6d4" },
    { label: "Biały", value: "#f8fafc" },
    { label: "Czarny", value: "#18181b" },
  ] as const;
</script>

<section class="flex flex-col gap-3.5">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Części w podglądzie
  </span>

  <Switch
    label={mode === "inlay"
      ? "Mapa (baza z rowkiem)"
      : "Mapa 3MF (Ziemia / Skały / Woda)"}
    bind:checked={showBase}
  />

  {#if mode === "inlay"}
    <div class="pl-0.5">
      <ColorSwatches bind:value={baseColor} options={baseSwatches} allowCustom />
    </div>
  {/if}

  <div class="flex flex-col gap-3 border-t border-line-subtle pt-3">
    <Switch
      label="Trasa (wyjmowana wkładka STL)"
      bind:checked={showInsert}
    />
    <div class="pl-0.5">
      <ColorSwatches
        bind:value={insertColor}
        options={insertSwatches}
        allowCustom
      />
    </div>
  </div>
</section>

{#if mode === "multicolor"}
  <section class="flex flex-col gap-3.5 border-t border-line-subtle pt-4">
    <div class="flex items-center justify-between">
      <span
        class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
      >
        Warstwy kolorów (AMS / 3MF)
      </span>
      {#if hasOsmWater && colorOptions.enable_water}
        <Badge tone="success">OSM Woda</Badge>
      {/if}
    </div>

    <div
      class="flex items-center justify-between rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2"
    >
      <span class="text-[13px] text-ink">Ziemia / Baza</span>
      <input
        type="color"
        bind:value={palette.terrain}
        aria-label="Kolor ziemi"
        class="h-6 w-9 cursor-pointer rounded-sm border border-line bg-transparent p-0"
      />
    </div>

    <div
      class="flex items-center justify-between gap-2 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2"
    >
      <div class="flex-1">
        <Switch label="Skały" bind:checked={colorOptions.enable_rock} />
      </div>
      <input
        type="color"
        bind:value={palette.rock}
        aria-label="Kolor skał"
        class="h-6 w-9 cursor-pointer rounded-sm border border-line bg-transparent p-0"
      />
    </div>

    <div
      class="flex items-center justify-between gap-2 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2"
    >
      <div class="flex-1">
        <Switch label="Woda" bind:checked={colorOptions.enable_water} />
      </div>
      <input
        type="color"
        bind:value={palette.water}
        aria-label="Kolor wody"
        class="h-6 w-9 cursor-pointer rounded-sm border border-line bg-transparent p-0"
      />
    </div>

    <div
      class="flex items-center justify-between rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2"
    >
      <span class="text-[13px] text-ink">Napis (tabliczka 3MF)</span>
      <input
        type="color"
        bind:value={palette.label}
        aria-label="Kolor napisu"
        class="h-6 w-9 cursor-pointer rounded-sm border border-line bg-transparent p-0"
      />
    </div>

    {#if colorOptions.enable_rock}
      <SliderField
        label="Skały od wysokości"
        bind:value={colorOptions.rock_min_elevation_m}
        min={400}
        max={2400}
        step={25}
        inputStep={10}
        precision={0}
        unit="m"
        onDragChange={onSliderDragChange}
      />

      <SliderField
        label="Skały od nachylenia"
        bind:value={colorOptions.rock_min_slope_deg}
        min={12}
        max={60}
        step={1}
        inputStep={1}
        precision={0}
        unit="°"
        onDragChange={onSliderDragChange}
      />
    {/if}

    {#if colorOptions.enable_water && !hasOsmWater}
      <SliderField
        label="Woda w dolinach (DEM)"
        bind:value={colorOptions.water_level_pct}
        min={0}
        max={25}
        step={1}
        inputStep={1}
        precision={0}
        unit="%"
        zeroLabel="Wył."
        onDragChange={onSliderDragChange}
      />
    {/if}

    <SliderField
      label="Grubość warstwy koloru"
      bind:value={colorOptions.color_depth_mm}
      min={0.6}
      max={3.0}
      step={0.2}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />
  </section>
{/if}
