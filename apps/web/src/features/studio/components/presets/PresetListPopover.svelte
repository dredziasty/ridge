<script lang="ts">
  import {
    Bookmark,
    ChevronDown,
    LoaderCircle,
    Pencil,
    Plus,
    RefreshCw,
    Star,
    Trash2,
  } from "@lucide/svelte";
  import { Badge, Button, Popover } from "@/shared/ui";
  import type { StudioPreset } from "../../model/presetConfig";
  import {
    presetPreviewSwatches,
    summarizePresetConfig,
  } from "./presetSummary";

  let {
    open = $bindable(false),
    presets,
    activePreset,
    isDirty,
    isLoading = false,
    isSaving = false,
    onSelectPreset,
    onOpenNewModal,
    onOpenOverwriteConfirm,
    onOpenEditModal,
    onSetDefault,
    onOpenDeleteConfirm,
  }: {
    open: boolean;
    presets: StudioPreset[];
    activePreset: StudioPreset | null;
    isDirty: boolean;
    isLoading?: boolean;
    isSaving?: boolean;
    onSelectPreset: (preset: StudioPreset) => void;
    onOpenNewModal: () => void;
    onOpenOverwriteConfirm: (preset: StudioPreset, e: MouseEvent) => void;
    onOpenEditModal: (preset: StudioPreset, e: MouseEvent) => void;
    onSetDefault: (preset: StudioPreset, e: MouseEvent) => void;
    onOpenDeleteConfirm: (preset: StudioPreset, e: MouseEvent) => void;
  } = $props();
</script>

<Popover
  bind:open
  align="left"
  side="bottom"
  panelClass="w-[336px] max-w-[calc(100vw-32px)] p-2"
  class="min-w-0 flex-1"
>
  {#snippet trigger()}
    <button
      type="button"
      onclick={() => (open = !open)}
      aria-expanded={open}
      title={activePreset
        ? `${activePreset.name}${activePreset.description ? ` — ${activePreset.description}` : ""}`
        : "Wybierz zapisany preset ustawień"}
      class="flex h-8 w-full min-w-0 cursor-pointer items-center justify-between gap-2 rounded-sm border border-line bg-elevated px-2.5 text-left text-xs text-ink transition-colors hover:border-line-strong hover:bg-elevated/80"
    >
      <span class="flex min-w-0 items-center gap-1.5">
        <Bookmark size={13} class="shrink-0 text-ink-muted" />
        <span class="truncate font-medium">
          {activePreset ? activePreset.name : "Własne ustawienia"}
        </span>
        {#if activePreset && isDirty}
          <span
            class="h-1.5 w-1.5 shrink-0 rounded-full bg-accent"
            title="Zmodyfikowano względem zapisanego presetu"
          ></span>
        {/if}
      </span>
      <ChevronDown
        size={13}
        class={[
          "shrink-0 text-ink-muted transition-transform",
          open ? "rotate-180" : "",
        ]}
      />
    </button>
  {/snippet}

  <div class="flex flex-col gap-1.5">
    <div
      class="flex items-center justify-between border-b border-line-subtle px-1.5 pb-1.5"
    >
      <span
        class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
      >
        Zapisane presety ({presets.length})
      </span>
      <Button
        size="sm"
        variant="ghost"
        onclick={onOpenNewModal}
        class="h-6 px-2 text-[11px]"
      >
        <Plus size={12} />
        <span>Nowy</span>
      </Button>
    </div>

    {#if isLoading && presets.length === 0}
      <div
        class="flex items-center justify-center gap-2 py-5 text-xs text-ink-muted"
      >
        <LoaderCircle size={14} class="animate-spin text-accent" />
        <span>Wczytywanie presetów...</span>
      </div>
    {:else if presets.length === 0}
      <p class="m-0 px-2 py-4 text-center text-xs text-ink-muted">
        Brak zapisanych presetów. Kliknij <strong>Nowy</strong>, aby zapisać
        bieżące ustawienia.
      </p>
    {:else}
      <div class="flex max-h-[320px] flex-col gap-1 overflow-y-auto pr-0.5">
        {#each presets as preset (preset.id)}
          {@const isActive = activePreset?.id === preset.id}
          <div
            class={[
              "group flex items-start gap-1.5 rounded-sm border px-2 py-1.5 transition-colors",
              isActive
                ? "border-accent/45 bg-accent-soft/55"
                : "border-transparent hover:border-line-subtle hover:bg-elevated/70",
            ]}
          >
            <button
              type="button"
              onclick={() => onSelectPreset(preset)}
              class="flex min-w-0 flex-1 cursor-pointer flex-col gap-0.5 text-left"
            >
              <div class="flex items-center gap-1.5">
                <span class="truncate text-xs font-medium text-ink">
                  {preset.name}
                </span>
                {#if preset.is_system}
                  <Badge tone="neutral">Systemowy</Badge>
                {/if}
                {#if preset.is_default}
                  <Star
                    size={11}
                    class="shrink-0 fill-accent text-accent"
                    aria-label="Domyślny preset"
                  />
                {/if}
                {#if isActive && isDirty}
                  <Badge tone="accent">zmieniono</Badge>
                {/if}
              </div>

              <div class="flex items-center gap-1.5">
                <span class="truncate font-mono text-[10px] text-ink-muted">
                  {summarizePresetConfig(preset.config)}
                </span>
                <span class="flex shrink-0 items-center gap-0.5">
                  {#each presetPreviewSwatches(preset.config) as hex, i (`${preset.id}-c-${i}`)}
                    <span
                      class="h-2.5 w-2.5 rounded-full border border-white/20"
                      style:background-color={hex}
                    ></span>
                  {/each}
                </span>
              </div>

              {#if preset.description}
                <span class="truncate text-[10px] text-ink-muted/85">
                  {preset.description}
                </span>
              {/if}
            </button>

            {#if preset.can_edit}
              <div class="flex shrink-0 items-center gap-0.5 pt-0.5">
                <button
                  type="button"
                  onclick={(e) => onOpenOverwriteConfirm(preset, e)}
                  disabled={isSaving}
                  title="Nadpisz bieżącymi ustawieniami Studia"
                  aria-label={`Nadpisz preset ${preset.name}`}
                  class="flex h-6 w-6 cursor-pointer items-center justify-center rounded-sm text-ink-muted transition-colors hover:bg-surface hover:text-ink disabled:opacity-40"
                >
                  <RefreshCw size={12} />
                </button>

                <button
                  type="button"
                  onclick={(e) => onOpenEditModal(preset, e)}
                  disabled={isSaving}
                  title="Edytuj nazwę, opis i domyślność"
                  aria-label={`Edytuj preset ${preset.name}`}
                  class="flex h-6 w-6 cursor-pointer items-center justify-center rounded-sm text-ink-muted transition-colors hover:bg-surface hover:text-ink disabled:opacity-40"
                >
                  <Pencil size={12} />
                </button>

                {#if !preset.is_default}
                  <button
                    type="button"
                    onclick={(e) => onSetDefault(preset, e)}
                    disabled={isSaving}
                    title="Ustaw jako domyślny dla nowych tras"
                    aria-label={`Ustaw ${preset.name} jako domyślny`}
                    class="flex h-6 w-6 cursor-pointer items-center justify-center rounded-sm text-ink-muted transition-colors hover:bg-surface hover:text-accent disabled:opacity-40"
                  >
                    <Star size={12} />
                  </button>
                {/if}

                <button
                  type="button"
                  onclick={(e) => onOpenDeleteConfirm(preset, e)}
                  disabled={isSaving}
                  title="Usuń preset"
                  aria-label={`Usuń preset ${preset.name}`}
                  class="flex h-6 w-6 cursor-pointer items-center justify-center rounded-sm text-ink-muted transition-colors hover:bg-danger-soft hover:text-danger disabled:opacity-40"
                >
                  <Trash2 size={12} />
                </button>
              </div>
            {/if}
          </div>
        {/each}
      </div>
    {/if}
  </div>
</Popover>
