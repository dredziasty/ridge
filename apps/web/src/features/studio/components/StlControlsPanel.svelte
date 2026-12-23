<script lang="ts">
  import type { Snippet } from "svelte";
  import { SegmentedControl } from "@/shared/ui";
  import type {
    ColorOptions,
    DemSourceMode,
    DemSourceUsed,
    InlayOptions,
    MaterialPalette,
    PrintMode,
    RoutePlace,
  } from "../model/studioTypes";
  import StlExportFooter from "./StlExportFooter.svelte";
  import ColorsControlsTab from "./tabs/ColorsControlsTab.svelte";
  import InlayControlsTab from "./tabs/InlayControlsTab.svelte";
  import LabelControlsTab from "./tabs/LabelControlsTab.svelte";
  import ShapeControlsTab from "./tabs/ShapeControlsTab.svelte";

  type InspectorTab = "shape" | "inlay" | "label" | "colors";

  let {
    mode,
    inlayOptions = $bindable(),
    colorOptions = $bindable(),
    palette = $bindable(),
    baseColor = $bindable("#e6e1d6"),
    insertColor = $bindable("#ef4444"),
    showBase = $bindable(true),
    showInsert = $bindable(true),
    demSource = $bindable<DemSourceMode>("auto"),
    demSourceUsed = null,
    demoMode = false,
    hasOsmWater,
    routeCoords = [],
    routePlaces = [],
    placesIndexed = true,
    canDownload,
    isExporting,
    isExportingToleranceTest = false,
    errorMessage,
    onSliderDragChange,
    onAutoRotate,
    onFillLabelFromRoute,
    onApplyPlaceLabel,
    onTogglePeakMarker,
    onDownloadToleranceTest,
    onDownloadBundle,
    onDownloadBaseStl,
    onDownloadBase3mf,
    onDownloadInsertStl,
    presetBar,
  }: {
    mode: PrintMode;
    inlayOptions: InlayOptions;
    colorOptions: ColorOptions;
    palette: MaterialPalette;
    baseColor: string;
    insertColor: string;
    showBase: boolean;
    showInsert: boolean;
    demSource?: DemSourceMode;
    demSourceUsed?: DemSourceUsed | null;
    demoMode?: boolean;
    hasOsmWater: boolean;
    routeCoords?: [number, number][];
    routePlaces?: RoutePlace[];
    placesIndexed?: boolean;
    canDownload: boolean;
    isExporting: boolean;
    isExportingToleranceTest?: boolean;
    errorMessage: string | null;
    onSliderDragChange?: (dragging: boolean) => void;
    onAutoRotate: () => void;
    onFillLabelFromRoute: () => void;
    onApplyPlaceLabel: (place: RoutePlace) => void;
    onTogglePeakMarker: (place: RoutePlace) => void;
    onDownloadToleranceTest: () => void;
    onDownloadBundle: () => void;
    onDownloadBaseStl: () => void;
    onDownloadBase3mf: () => void;
    onDownloadInsertStl: () => void;
    presetBar?: Snippet;
  } = $props();

  let activeTab = $state<InspectorTab>("shape");

  const inspectorTabs = [
    { value: "shape", label: "Bryła" },
    { value: "inlay", label: "Montaż" },
    { value: "label", label: "Napisy" },
    { value: "colors", label: "Kolory" },
  ] as const;

  let selectedPeakIds = $derived(
    new Set(inlayOptions.peak_markers.points_geo.map((p) => p.id)),
  );
</script>

<aside
  class="flex h-full w-full flex-col border-t border-line bg-surface lg:w-[368px] lg:shrink-0 lg:border-t-0 lg:border-l"
>
  {@render presetBar?.()}

  <div class="border-b border-line-subtle px-4 py-3">
    <SegmentedControl
      bind:value={activeTab}
      options={inspectorTabs}
      size="sm"
    />
  </div>

  <div class="flex flex-1 flex-col gap-5 overflow-y-auto px-4 py-4">
    {#if activeTab === "shape"}
      <ShapeControlsTab
        bind:inlayOptions
        bind:demSource
        {demSourceUsed}
        {demoMode}
        {routeCoords}
        {routePlaces}
        {selectedPeakIds}
        {onSliderDragChange}
        {onAutoRotate}
        {onTogglePeakMarker}
      />
    {:else if activeTab === "inlay"}
      <InlayControlsTab
        bind:inlayOptions
        {isExportingToleranceTest}
        {onSliderDragChange}
        {onDownloadToleranceTest}
      />
    {:else if activeTab === "label"}
      <LabelControlsTab
        bind:inlayOptions
        {routePlaces}
        {placesIndexed}
        {selectedPeakIds}
        {onSliderDragChange}
        {onFillLabelFromRoute}
        {onApplyPlaceLabel}
        {onTogglePeakMarker}
      />
    {:else}
      <ColorsControlsTab
        {mode}
        bind:colorOptions
        bind:palette
        bind:baseColor
        bind:insertColor
        bind:showBase
        bind:showInsert
        {hasOsmWater}
        {onSliderDragChange}
      />
    {/if}
  </div>

  <StlExportFooter
    {mode}
    {canDownload}
    {isExporting}
    {errorMessage}
    {onDownloadBundle}
    {onDownloadBaseStl}
    {onDownloadBase3mf}
    {onDownloadInsertStl}
  />
</aside>
