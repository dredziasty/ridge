<script lang="ts">
  import { Wrench } from "@lucide/svelte";
  import { Button, SliderField, Switch } from "@/shared/ui";
  import {
    isMagnetMount,
    type InlayOptions,
    type MountType,
  } from "../../model/studioTypes";

  let {
    inlayOptions = $bindable(),
    isExportingToleranceTest = false,
    onSliderDragChange,
    onDownloadToleranceTest,
  }: {
    inlayOptions: InlayOptions;
    isExportingToleranceTest?: boolean;
    onSliderDragChange?: (dragging: boolean) => void;
    onDownloadToleranceTest: () => void;
  } = $props();

  const mountOptions: readonly {
    value: MountType;
    label: string;
    hint: string;
  }[] = [
    { value: "none", label: "Brak", hint: "Płaski spód" },
    { value: "magnet_center", label: "1× środek", hint: "Standardowy magnes" },
    { value: "magnet_dual", label: "2× para", hint: "Podłużne prostokąty" },
    { value: "magnet_quad", label: "4× rogi", hint: "Duże płytki 150+ mm" },
    { value: "keyhole", label: "Wieszak", hint: "Keyhole na ścianę" },
  ];

  function selectMountType(next: MountType) {
    inlayOptions.mount_type = next;
    inlayOptions.magnet_enabled = isMagnetMount(next);
  }

  let showMagnetSliders = $derived(isMagnetMount(inlayOptions.mount_type));
</script>

<section class="flex flex-col gap-4">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Pasowanie wkładki trasy
  </span>

  <SliderField
    label="Szerokość wkładki"
    bind:value={inlayOptions.insert_width_mm}
    min={1.4}
    max={6.0}
    step={0.2}
    inputStep={0.1}
    precision={1}
    unit="mm"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Luz montażowy (na stronę)"
    bind:value={inlayOptions.clearance_mm}
    min={0.05}
    max={0.5}
    step={0.05}
    inputStep={0.01}
    precision={2}
    unit="mm"
    hint="0.15–0.25 mm dobrze sprawdza się na dyszy 0.4 mm"
    onDragChange={onSliderDragChange}
  />

  <SliderField
    label="Wystawanie nad teren"
    bind:value={inlayOptions.protrude_mm}
    min={0.0}
    max={2.5}
    step={0.1}
    inputStep={0.05}
    precision={1}
    unit="mm"
    showSign
    onDragChange={onSliderDragChange}
  />
</section>

<section class="flex flex-col gap-3.5 border-t border-line-subtle pt-4">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Mocowanie od spodu (z = 0)
  </span>

  <div class="grid grid-cols-2 gap-1.5">
    {#each mountOptions as opt (opt.value)}
      <Button
        size="sm"
        variant="secondary"
        active={inlayOptions.mount_type === opt.value}
        onclick={() => selectMountType(opt.value)}
        title={opt.hint}
        class={opt.value === "keyhole" ? "col-span-2" : ""}
      >
        <span>{opt.label}</span>
      </Button>
    {/each}
  </div>

  {#if showMagnetSliders}
    <SliderField
      label="Średnica magnesu"
      bind:value={inlayOptions.magnet_diameter_mm}
      min={5}
      max={25}
      step={0.5}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />

    <SliderField
      label="Głębokość wnęki"
      bind:value={inlayOptions.magnet_depth_mm}
      min={1.0}
      max={5.0}
      step={0.2}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />
  {:else if inlayOptions.mount_type === "keyhole"}
    <p
      class="m-0 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2 text-[11px] leading-relaxed text-ink-muted"
    >
      Wycięcie typu <strong>keyhole</strong> z wewnętrznym podcięciem pod łeb
      wkrętu lub gwoździa (Ø do 8.5 mm). Drukuje się bez podpór (zalecana
      grubość podstawy min. 6.2 mm).
    </p>
  {/if}
</section>

<section class="flex flex-col gap-4 border-t border-line-subtle pt-4">
  <span class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted">
    Zawieszka / brelok
  </span>

  <Switch
    label="Oczko przelotowe u góry"
    description="Otwór na kółko od kluczy lub sznurek"
    bind:checked={inlayOptions.keychain_hole_enabled}
  />

  {#if inlayOptions.keychain_hole_enabled}
    <SliderField
      label="Średnica otworu"
      bind:value={inlayOptions.keychain_hole_diameter_mm}
      min={2.5}
      max={8.0}
      step={0.5}
      inputStep={0.1}
      precision={1}
      unit="mm"
      onDragChange={onSliderDragChange}
    />
  {/if}
</section>

<section
  class="flex flex-col gap-2.5 rounded-md border border-line-subtle bg-elevated/45 p-3"
>
  <div class="flex items-center justify-between gap-2">
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-secondary"
    >
      Test pasowania 25×25 mm
    </span>
    <span class="font-mono text-[10px] text-ink-muted">~10 min · ~3 g</span>
  </div>
  <p class="m-0 text-[11px] leading-relaxed text-ink-muted">
    Płytka z rowkiem ({inlayOptions.insert_width_mm.toFixed(1)} mm, luz
    {inlayOptions.clearance_mm.toFixed(2)} mm) + pasek wkładki (+{inlayOptions.protrude_mm.toFixed(
      1,
    )} mm){showMagnetSliders
      ? ` + gniazdo Ø${inlayOptions.magnet_diameter_mm.toFixed(1)}×${inlayOptions.magnet_depth_mm.toFixed(1)} mm`
      : inlayOptions.mount_type === "keyhole"
        ? " + wieszak keyhole"
        : ""}.
  </p>
  <Button
    size="sm"
    variant="secondary"
    fullWidth
    onclick={onDownloadToleranceTest}
    disabled={isExportingToleranceTest}
  >
    <Wrench size={13} />
    <span>
      {isExportingToleranceTest
        ? "Generowanie testu..."
        : "Pobierz test pasowania (STL)"}
    </span>
  </Button>
</section>

<p
  class="m-0 rounded-sm border border-line-subtle bg-elevated/45 px-3 py-2 text-[11px] leading-relaxed text-ink-muted"
>
  Mapa i wkładka trasy drukują się osobno, płasko na stole (z = 0), bez podpór.
</p>
