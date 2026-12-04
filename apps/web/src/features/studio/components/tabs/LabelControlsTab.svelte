<script lang="ts">
  import { Check, Home, MapPin, Mountain, Sparkles } from "@lucide/svelte";
  import {
    Badge,
    Button,
    SegmentedControl,
    SliderField,
    Switch,
  } from "@/shared/ui";
  import type {
    InlayOptions,
    LabelPlacement,
    PeakMarkerStyle,
    RoutePlace,
  } from "../../model/studioTypes";

  let {
    inlayOptions = $bindable(),
    routePlaces = [],
    placesIndexed = true,
    selectedPeakIds,
    onSliderDragChange,
    onFillLabelFromRoute,
    onApplyPlaceLabel,
    onTogglePeakMarker,
  }: {
    inlayOptions: InlayOptions;
    routePlaces?: RoutePlace[];
    placesIndexed?: boolean;
    selectedPeakIds: Set<string>;
    onSliderDragChange?: (dragging: boolean) => void;
    onFillLabelFromRoute: () => void;
    onApplyPlaceLabel: (place: RoutePlace) => void;
    onTogglePeakMarker: (place: RoutePlace) => void;
  } = $props();

  const labelPlacementOptions: readonly {
    value: LabelPlacement;
    label: string;
  }[] = [
    { value: "front_plaque", label: "Tabliczka" },
    { value: "bottom_deboss", label: "Spód (grawer)" },
  ];

  const markerStyleOptions: readonly {
    value: PeakMarkerStyle;
    label: string;
  }[] = [
    { value: "cone", label: "Stożek" },
    { value: "cross", label: "Krzyżyk" },
    { value: "pin", label: "Pin" },
  ];

  let peakSuggestions = $derived(routePlaces.slice(0, 6));
</script>

<section class="flex flex-col gap-3.5">
  <div class="flex items-center justify-between gap-2">
    <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
      Napis / grawer 3D
    </span>
    <Button
      size="sm"
      variant="ghost"
      onclick={onFillLabelFromRoute}
      title="Wstaw nazwę trasy oraz dystans i przewyższenie"
      class="h-6 px-2 text-[11px]"
    >
      <Sparkles size={12} />
      <span>Z trasy</span>
    </Button>
  </div>

  <Switch
    label="Dodaj napis 3D do modelu"
    description="Obsługuje polskie znaki (ĄĆĘŁŃÓŚŹŻ)"
    bind:checked={inlayOptions.label.enabled}
  />

  {#if peakSuggestions.length > 0}
    <div class="flex flex-col gap-1.5">
      <span class="text-[11px] text-ink-muted">
        Wykryte miejsca w kadrze (kliknij, aby wstawić tytuł):
      </span>
      <div class="flex flex-wrap gap-1.5">
        {#each peakSuggestions as place (place.id)}
          <button
            type="button"
            onclick={() => onApplyPlaceLabel(place)}
            title={place.on_route
              ? "Na trasie — kliknij, aby użyć jako tytułu napisu"
              : `W kadrze (${Math.round(place.distance_to_route_m)} m od trasy)`}
            class={[
              "inline-flex cursor-pointer items-center gap-1 rounded-full border px-2 py-1 text-[11px] transition-colors",
              place.on_route
                ? "border-accent/35 bg-accent-soft/70 text-ink hover:bg-accent-soft"
                : "border-line-subtle bg-elevated/60 text-ink-secondary hover:border-line hover:text-ink",
            ]}
          >
            {#if place.kind === "hut"}
              <Home size={11} class="shrink-0 text-accent" />
            {:else}
              <Mountain size={11} class="shrink-0 text-accent" />
            {/if}
            <span class="max-w-[160px] truncate">{place.name}</span>
            {#if place.elevation_m !== null}
              <span class="font-mono text-[10px] text-ink-muted">
                {place.elevation_m} m
              </span>
            {/if}
          </button>
        {/each}
      </div>
    </div>
  {/if}

  {#if inlayOptions.label.enabled}
    <div class="flex flex-col gap-1.5">
      <span class="text-xs text-ink-secondary">Umiejscowienie</span>
      <SegmentedControl
        bind:value={inlayOptions.label.placement}
        options={labelPlacementOptions}
        size="sm"
      />
    </div>

    <label class="flex flex-col gap-1.5">
      <span class="text-xs text-ink-secondary">Tytuł (główna linia)</span>
      <input
        type="text"
        bind:value={inlayOptions.label.title}
        maxlength="42"
        placeholder="np. Rysy 2499 m"
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    <label class="flex flex-col gap-1.5">
      <span class="text-xs text-ink-secondary">Podtytuł (opcjonalnie)</span>
      <input
        type="text"
        bind:value={inlayOptions.label.subtitle}
        maxlength="48"
        placeholder="np. 14.2 km · +1120 m"
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    <SliderField
      label="Rozmiar liter"
      bind:value={inlayOptions.label.font_size_mm}
      min={3.5}
      max={10.0}
      step={0.5}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />

    <SliderField
      label={inlayOptions.label.placement === "front_plaque"
        ? "Wysokość wytłoczenia"
        : "Głębokość graweru"}
      bind:value={inlayOptions.label.depth_mm}
      min={0.4}
      max={1.6}
      step={0.1}
      inputStep={0.05}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />

    <p
      class="m-0 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2 text-[11px] leading-relaxed text-ink-muted"
    >
      {#if inlayOptions.label.placement === "front_plaque"}
        Tabliczka tworzy płaską półkę czołową z wypukłym napisem. W trybie
        <strong>Wielokolor (3MF)</strong> litery mają osobny kolor AMS.
      {:else}
        Grawer na spodzie jest automatycznie odbity lustrzanie, dzięki czemu po
        odwróceniu wydruku czyta się poprawnie od lewej do prawej.
      {/if}
    </p>
  {/if}
</section>

<section class="flex flex-col gap-3.5 border-t border-line-subtle pt-4">
  <div class="flex items-center justify-between gap-2">
    <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
      Znaczniki szczytów 3D
    </span>
    {#if inlayOptions.peak_markers.enabled && inlayOptions.peak_markers.points_geo.length > 0}
      <Badge tone="accent">
        <MapPin size={10} />
        <span>{inlayOptions.peak_markers.points_geo.length}</span>
      </Badge>
    {/if}
  </div>

  <Switch
    label="Pokaż znaczniki szczytów 3D"
    description="Pin / krzyżyk / stożek na wybranych szczytach (kolor wkładki lub napisu w 3MF)"
    bind:checked={inlayOptions.peak_markers.enabled}
  />

  {#if inlayOptions.peak_markers.enabled}
    <div class="flex flex-col gap-1.5">
      <span class="text-xs text-ink-secondary">Kształt znacznika</span>
      <SegmentedControl
        bind:value={inlayOptions.peak_markers.style}
        options={markerStyleOptions}
        size="sm"
      />
    </div>

    <SliderField
      label="Wysokość znacznika"
      bind:value={inlayOptions.peak_markers.height_mm}
      min={1.2}
      max={5.0}
      step={0.2}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />

    <SliderField
      label="Średnica / rozmiar"
      bind:value={inlayOptions.peak_markers.size_mm}
      min={1.6}
      max={5.0}
      step={0.2}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />

    {#if !placesIndexed}
      <p
        class="m-0 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2 text-[11px] text-ink-muted"
      >
        Baza miejsc <code>places</code> jest pusta. Uruchom
        <code>just import-places</code>, aby wykrywać szczyty i schroniska.
      </p>
    {:else if routePlaces.length === 0}
      <p
        class="m-0 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2 text-[11px] text-ink-muted"
      >
        Brak szczytów ani schronisk w obecnym kadrze DEM. Zwiększ margines, aby
        objąć okoliczne wierzchołki.
      </p>
    {:else}
      <div class="flex flex-col gap-1.5">
        <span class="text-xs text-ink-secondary">
          Szczyty i schroniska w kadrze
        </span>
        <div class="flex max-h-48 flex-col gap-1 overflow-y-auto pr-0.5">
          {#each routePlaces as place (place.id)}
            {@const active = selectedPeakIds.has(place.id)}
            <button
              type="button"
              onclick={() => onTogglePeakMarker(place)}
              class={[
                "flex cursor-pointer items-center justify-between gap-2 rounded-sm border px-2.5 py-1.5 text-left text-xs transition-colors",
                active
                  ? "border-accent/50 bg-accent-soft/75 text-ink"
                  : "border-line-subtle bg-elevated/45 text-ink-secondary hover:border-line hover:text-ink",
              ]}
            >
              <span class="flex min-w-0 items-center gap-1.5">
                {#if place.kind === "hut"}
                  <Home size={12} class="shrink-0 text-accent" />
                {:else}
                  <Mountain size={12} class="shrink-0 text-accent" />
                {/if}
                <span class="truncate font-medium">{place.name}</span>
                {#if place.on_route}
                  <span
                    class="shrink-0 rounded bg-accent/20 px-1 py-0.5 text-[9px] font-semibold uppercase text-accent"
                  >
                    trasa
                  </span>
                {/if}
              </span>
              <span class="flex shrink-0 items-center gap-1.5">
                {#if place.elevation_m !== null}
                  <span class="font-mono text-[11px] text-ink-muted">
                    {place.elevation_m} m
                  </span>
                {/if}
                <span
                  class={[
                    "flex h-4 w-4 items-center justify-center rounded-sm border",
                    active
                      ? "border-accent bg-accent text-canvas"
                      : "border-line bg-canvas/40 text-transparent",
                  ]}
                >
                  <Check size={11} />
                </span>
              </span>
            </button>
          {/each}
        </div>
      </div>
    {/if}
  {/if}
</section>
