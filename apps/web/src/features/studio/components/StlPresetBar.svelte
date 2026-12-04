<script lang="ts">
  import { Check, Plus, Save, Star } from "@lucide/svelte";
  import { Button } from "@/shared/ui";
  import type { PresetConfig, StudioPreset } from "../model/presetConfig";
  import PresetConfirmDeleteModal from "./presets/PresetConfirmDeleteModal.svelte";
  import PresetConfirmOverwriteModal from "./presets/PresetConfirmOverwriteModal.svelte";
  import PresetEditModal from "./presets/PresetEditModal.svelte";
  import PresetListPopover from "./presets/PresetListPopover.svelte";
  import PresetSaveModal from "./presets/PresetSaveModal.svelte";

  let {
    presets,
    activePreset,
    currentConfig,
    isDirty,
    isLoading = false,
    isSaving = false,
    error = null,
    onApplyPreset,
    onCreatePreset,
    onOverwritePreset,
    onUpdatePresetMeta,
    onDeletePreset,
  }: {
    presets: StudioPreset[];
    activePreset: StudioPreset | null;
    currentConfig: PresetConfig;
    isDirty: boolean;
    isLoading?: boolean;
    isSaving?: boolean;
    error?: string | null;
    onApplyPreset: (preset: StudioPreset) => void;
    onCreatePreset: (payload: {
      name: string;
      description: string;
      is_default: boolean;
    }) => Promise<void>;
    onOverwritePreset: (id: string) => Promise<void>;
    onUpdatePresetMeta: (
      id: string,
      meta: { name?: string; description?: string; is_default?: boolean },
    ) => Promise<void>;
    onDeletePreset: (id: string) => Promise<void>;
  } = $props();

  let dropdownOpen = $state(false);
  let justSaved = $state(false);
  let justSavedTimer: ReturnType<typeof setTimeout> | null = null;

  let saveModalOpen = $state(false);
  let editModalOpen = $state(false);
  let editingPreset = $state<StudioPreset | null>(null);
  let confirmOverwriteOpen = $state(false);
  let confirmOverwritePreset = $state<StudioPreset | null>(null);
  let confirmDeleteOpen = $state(false);
  let confirmDeletePreset = $state<StudioPreset | null>(null);

  let editablePresets = $derived(presets.filter((p) => p.can_edit));

  function flashSaved() {
    justSaved = true;
    if (justSavedTimer !== null) clearTimeout(justSavedTimer);
    justSavedTimer = setTimeout(() => {
      justSaved = false;
      justSavedTimer = null;
    }, 1800);
  }

  function openSaveModal() {
    dropdownOpen = false;
    saveModalOpen = true;
  }

  function openEditModal(preset: StudioPreset, e: MouseEvent) {
    e.stopPropagation();
    dropdownOpen = false;
    editingPreset = preset;
    editModalOpen = true;
  }

  function openOverwriteConfirm(preset: StudioPreset, e: MouseEvent) {
    e.stopPropagation();
    dropdownOpen = false;
    confirmOverwritePreset = preset;
    confirmOverwriteOpen = true;
  }

  function openDeleteConfirm(preset: StudioPreset, e: MouseEvent) {
    e.stopPropagation();
    dropdownOpen = false;
    confirmDeletePreset = preset;
    confirmDeleteOpen = true;
  }

  async function handleQuickOverwrite() {
    if (!activePreset || !activePreset.can_edit || isSaving) return;
    try {
      await onOverwritePreset(activePreset.id);
      flashSaved();
    } catch {
      // Error surfaced via presetState.error
    }
  }

  async function handleSetDefault(preset: StudioPreset, e: MouseEvent) {
    e.stopPropagation();
    if (preset.is_default || isSaving) return;
    try {
      await onUpdatePresetMeta(preset.id, { is_default: true });
    } catch {
      // Error surfaced via presetState.error
    }
  }

  function handleSelectPreset(preset: StudioPreset) {
    onApplyPreset(preset);
    dropdownOpen = false;
  }

  $effect(() => {
    return () => {
      if (justSavedTimer !== null) clearTimeout(justSavedTimer);
    };
  });
</script>

<div class="flex flex-col gap-1.5 border-b border-line-subtle bg-canvas/35 px-4 py-2.5">
  <div class="flex items-center justify-between gap-2">
    <span
      class="text-[10px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Preset ustawień
    </span>
    {#if justSaved}
      <span class="inline-flex items-center gap-1 text-[11px] font-medium text-success">
        <Check size={12} />
        <span>Zapisano preset</span>
      </span>
    {:else if activePreset && isDirty}
      <span class="text-[10px] font-medium text-accent">Zmieniono</span>
    {:else if activePreset?.is_default}
      <span class="inline-flex items-center gap-1 text-[10px] text-ink-muted">
        <Star size={10} class="fill-accent text-accent" />
        <span>Domyślny</span>
      </span>
    {/if}
  </div>

  <div class="flex items-center gap-1.5">
    <PresetListPopover
      bind:open={dropdownOpen}
      {presets}
      {activePreset}
      {isDirty}
      {isLoading}
      {isSaving}
      onSelectPreset={handleSelectPreset}
      onOpenNewModal={openSaveModal}
      onOpenOverwriteConfirm={openOverwriteConfirm}
      onOpenEditModal={openEditModal}
      onSetDefault={handleSetDefault}
      onOpenDeleteConfirm={openDeleteConfirm}
    />

    {#if activePreset && activePreset.can_edit && isDirty}
      <Button
        size="sm"
        variant="primary"
        onclick={handleQuickOverwrite}
        disabled={isSaving}
        title={`Zaktualizuj preset „${activePreset.name}” bieżącymi ustawieniami`}
        class="h-8 shrink-0 px-2.5 text-xs"
      >
        <Save size={13} />
        <span>Aktualizuj</span>
      </Button>
    {/if}

    <Button
      size="sm"
      variant={activePreset && !activePreset.can_edit && isDirty
        ? "primary"
        : "secondary"}
      onclick={openSaveModal}
      disabled={isSaving}
      title="Zapisz bieżące ustawienia jako nowy preset lub nadpisz istniejący"
      class="h-8 shrink-0 px-2 text-xs"
    >
      <Plus size={13} />
      {#if !(activePreset && activePreset.can_edit && isDirty)}
        <span>Zapisz</span>
      {/if}
    </Button>
  </div>

  {#if error}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-2 py-1 text-[11px] text-danger"
    >
      {error}
    </p>
  {/if}
</div>

<PresetSaveModal
  bind:open={saveModalOpen}
  {editablePresets}
  {activePreset}
  {currentConfig}
  {isSaving}
  {onCreatePreset}
  {onOverwritePreset}
  onSaved={flashSaved}
/>

<PresetEditModal
  bind:open={editModalOpen}
  preset={editingPreset}
  {isSaving}
  {onUpdatePresetMeta}
/>

<PresetConfirmOverwriteModal
  bind:open={confirmOverwriteOpen}
  preset={confirmOverwritePreset}
  {currentConfig}
  {isSaving}
  {onOverwritePreset}
  onSaved={flashSaved}
/>

<PresetConfirmDeleteModal
  bind:open={confirmDeleteOpen}
  preset={confirmDeletePreset}
  {isSaving}
  {onDeletePreset}
/>
