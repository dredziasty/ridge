<script lang="ts">
  import {
    Bookmark,
    ChevronDown,
    LoaderCircle,
    Pencil,
    RefreshCw,
    Star,
    Trash2,
  } from "@lucide/svelte";
  import {
    ActionMenu,
    Badge,
    Popover,
    type ActionMenuItem,
  } from "@/shared/ui";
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
    onOpenOverwriteConfirm: (preset: StudioPreset) => void;
    onOpenEditModal: (preset: StudioPreset) => void;
    onSetDefault: (preset: StudioPreset) => void;
    onOpenDeleteConfirm: (preset: StudioPreset) => void;
  } = $props();

  function buildPresetMenu(preset: StudioPreset): ActionMenuItem[] {
    const items: ActionMenuItem[] = [
      {
        id: "overwrite",
        label: "Nadpisz bieżącymi",
        icon: RefreshCw,
        disabled: isSaving,
        onclick: () => onOpenOverwriteConfirm(preset),
      },
      {
        id: "edit",
        label: "Edytuj",
        icon: Pencil,
        disabled: isSaving,
        onclick: () => onOpenEditModal(preset),
      },
    ];
    if (!preset.is_default) {
      items.push({
        id: "default",
        label: "Ustaw jako domyślny",
        icon: Star,
        disabled: isSaving,
        onclick: () => onSetDefault(preset),
      });
    }
    items.push({
      id: "delete",
      label: "Usuń",
      icon: Trash2,
      tone: "danger",
      separatorBefore: true,
      disabled: isSaving,
      onclick: () => onOpenDeleteConfirm(preset),
    });
    return items;
  }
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
        : "Wybierz preset"}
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
            title="Zmodyfikowano względem presetu"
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
    <div class="border-b border-line-subtle px-1.5 pb-1.5">
      <span
        class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
      >
        Presety ({presets.length})
      </span>
    </div>

    {#if isLoading && presets.length === 0}
      <div
        class="flex items-center justify-center gap-2 py-5 text-xs text-ink-muted"
      >
        <LoaderCircle size={14} class="animate-spin text-accent" />
        <span>Ładowanie...</span>
      </div>
    {:else if presets.length === 0}
      <p class="m-0 px-2 py-4 text-center text-xs text-ink-muted">
        Brak zapisanych presetów.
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
              <ActionMenu
                items={buildPresetMenu(preset)}
                label={`Akcje presetu ${preset.name}`}
                triggerClass="h-6 w-6 shrink-0"
                menuWidthClass="w-44"
              />
            {/if}
          </div>
        {/each}
      </div>
    {/if}
  </div>
</Popover>
