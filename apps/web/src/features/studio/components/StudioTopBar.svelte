<script lang="ts">
  import {
    ArrowLeft,
    Box,
    Check,
    Copy,
    Eye,
    LoaderCircle,
    Redo2,
    RotateCcw,
    Undo2,
  } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button, SegmentedControl } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import DemoBanner from "@/features/demo/components/DemoBanner.svelte";
  import type { PrintMode } from "../model/studioTypes";

  let {
    mode = $bindable<PrintMode>("inlay"),
    routeName,
    distanceKm,
    ascentM,
    demoMode = false,
    isReadOnlyRoute,
    isCopyingRoute,
    isExporting,
    saveStatus,
    canUndo,
    canRedo,
    onCopyViewerRoute,
    onUndo,
    onRedo,
    onResetOptions,
  }: {
    mode: PrintMode;
    routeName: string | null;
    distanceKm: number;
    ascentM: number | null;
    demoMode?: boolean;
    isReadOnlyRoute: boolean;
    isCopyingRoute: boolean;
    isExporting: boolean;
    saveStatus: "idle" | "saving" | "saved";
    canUndo: boolean;
    canRedo: boolean;
    onCopyViewerRoute: () => void;
    onUndo: () => void;
    onRedo: () => void;
    onResetOptions: () => void;
  } = $props();

  const modeOptions = [
    { value: "inlay", label: "1 kolor (STL)" },
    { value: "multicolor", label: "Wielokolor (3MF)" },
  ] as const;
</script>

<header
  class="flex h-13 shrink-0 items-center justify-between gap-3 border-b border-line bg-surface px-3.5"
>
  <div class="flex min-w-0 items-center gap-2.5">
    <Button
      size="sm"
      variant="ghost"
      onclick={() => navigateTo("/")}
      disabled={isExporting}
    >
      <ArrowLeft size={15} />
      <span>Mapa</span>
    </Button>

    <div class="h-5 w-px bg-line-subtle"></div>

    <div
      class="flex h-7 w-7 shrink-0 items-center justify-center rounded-sm bg-accent-soft text-accent"
    >
      <Box size={15} />
    </div>

    <div class="min-w-0 leading-tight">
      <h1 class="m-0 truncate text-sm font-semibold text-ink">
        {routeName ?? "Studio 3D"}
      </h1>
      {#if distanceKm > 0}
        <p class="m-0 font-mono text-[11px] text-ink-muted tabular-nums">
          {distanceKm.toFixed(2)} km
          {#if ascentM !== null}
            · ↗ {Math.round(ascentM)} m
          {/if}
        </p>
      {/if}
    </div>
  </div>

  <div class="hidden w-72 md:block">
    <SegmentedControl bind:value={mode} options={modeOptions} size="sm" />
  </div>

  <div class="flex items-center gap-2">
    {#if saveStatus === "saving"}
      <span
        class="hidden items-center gap-1 text-[11px] text-ink-muted sm:inline-flex"
      >
        <LoaderCircle size={12} class="animate-spin text-accent" />
        <span>Zapisywanie...</span>
      </span>
    {:else if saveStatus === "saved"}
      <span
        class="hidden items-center gap-1 text-[11px] text-success sm:inline-flex"
      >
        <Check size={12} />
        <span>Zapisano</span>
      </span>
    {/if}

    {#if isReadOnlyRoute}
      <span
        class="hidden items-center gap-1 rounded-sm border border-info/35 bg-info-soft px-2 py-0.5 text-[11px] font-medium text-info sm:inline-flex"
        title="Trasa tylko do podglądu — ustawienia Studia 3D zapisują się na Twoim koncie"
      >
        <Eye size={12} />
        <span>Podgląd</span>
      </span>
      <Button
        size="sm"
        variant="secondary"
        onclick={onCopyViewerRoute}
        disabled={isCopyingRoute || isExporting}
        title="Utwórz własną kopię tej trasy"
      >
        <Copy size={13} />
        <span class="hidden sm:inline">
          {isCopyingRoute ? "Kopiowanie..." : "Kopiuj trasę"}
        </span>
      </Button>
    {/if}

    <div class="flex items-center gap-0.5">
      <Button
        size="sm"
        variant="ghost"
        onclick={onUndo}
        disabled={!canUndo || isExporting}
        title="Cofnij (Ctrl+Z)"
        aria-label="Cofnij"
      >
        <Undo2 size={14} />
      </Button>
      <Button
        size="sm"
        variant="ghost"
        onclick={onRedo}
        disabled={!canRedo || isExporting}
        title="Ponów (Ctrl+Y)"
        aria-label="Ponów"
      >
        <Redo2 size={14} />
      </Button>
    </div>

    <div class="h-4 w-px bg-line-subtle"></div>

    <Button
      size="sm"
      variant="ghost"
      onclick={onResetOptions}
      disabled={isExporting}
      title="Przywróć domyślne parametry"
    >
      <RotateCcw size={14} />
      <span class="hidden sm:inline">Resetuj</span>
    </Button>

    {#if demoMode}
      <DemoBanner compact class="hidden sm:inline-flex" />
    {:else}
      <UserMenu />
    {/if}
  </div>
</header>

<div class="border-b border-line-subtle bg-surface px-3.5 py-2 md:hidden">
  <SegmentedControl bind:value={mode} options={modeOptions} size="sm" />
</div>
