<script lang="ts">
  import { untrack } from "svelte";
  import { Button, Modal, SegmentedControl, Switch } from "@/shared/ui";
  import type { PresetConfig, StudioPreset } from "../../model/presetConfig";
  import { summarizePresetConfig } from "./presetSummary";

  type SaveDialogMode = "new" | "overwrite";

  let {
    open = $bindable(false),
    editablePresets,
    activePreset,
    currentConfig,
    isSaving = false,
    onCreatePreset,
    onOverwritePreset,
    onSaved,
  }: {
    open: boolean;
    editablePresets: StudioPreset[];
    activePreset: StudioPreset | null;
    currentConfig: PresetConfig;
    isSaving?: boolean;
    onCreatePreset: (payload: {
      name: string;
      description: string;
      is_default: boolean;
    }) => Promise<void>;
    onOverwritePreset: (id: string) => Promise<void>;
    onSaved: () => void;
  } = $props();

  let saveDialogMode = $state<SaveDialogMode>("new");
  let newName = $state("");
  let newDescription = $state("");
  let newIsDefault = $state(false);
  let overwriteTargetId = $state("");
  let saveModalError = $state<string | null>(null);

  const saveModeOptions = [
    { value: "new", label: "Nowy preset" },
    { value: "overwrite", label: "Nadpisz istniejący" },
  ] as const;

  let wasOpen = false;

  $effect(() => {
    if (!open) {
      wasOpen = false;
      return;
    }
    if (wasOpen) return;
    wasOpen = true;

    untrack(() => {
      saveDialogMode = "new";
      newName = "";
      newDescription = "";
      newIsDefault = editablePresets.length === 0;
      overwriteTargetId =
        (activePreset?.can_edit ? activePreset.id : null) ??
        editablePresets[0]?.id ??
        "";
      saveModalError = null;
    });
  });

  async function handleSubmit(e: SubmitEvent) {
    e.preventDefault();
    saveModalError = null;

    if (saveDialogMode === "new") {
      const trimmed = newName.trim();
      if (!trimmed) {
        saveModalError = "Podaj nazwę presetu.";
        return;
      }
      try {
        await onCreatePreset({
          name: trimmed,
          description: newDescription.trim(),
          is_default: newIsDefault,
        });
        open = false;
        onSaved();
      } catch (err) {
        saveModalError =
          err instanceof Error ? err.message : "Nie udało się zapisać presetu.";
      }
      return;
    }

    if (!overwriteTargetId) {
      saveModalError = "Wybierz preset do nadpisania.";
      return;
    }
    try {
      await onOverwritePreset(overwriteTargetId);
      open = false;
      onSaved();
    } catch (err) {
      saveModalError =
        err instanceof Error
          ? err.message
          : "Nie udało się nadpisać presetu.";
    }
  }
</script>

<Modal bind:open title="Zapisz ustawienia jako preset">
  <form
    id="studio-preset-save-form"
    onsubmit={handleSubmit}
    class="flex flex-col gap-3.5"
  >
    {#if editablePresets.length > 0}
      <SegmentedControl
        bind:value={saveDialogMode}
        options={saveModeOptions}
        size="sm"
      />
    {/if}

    {#if saveDialogMode === "new"}
      <label class="flex flex-col gap-1">
        <span class="text-xs font-medium text-ink-secondary">Nazwa presetu</span>
        <input
          type="text"
          bind:value={newName}
          maxlength="64"
          required
          placeholder="np. Tatry 110 mm AMS"
          class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
      </label>

      <label class="flex flex-col gap-1">
        <span class="text-xs font-medium text-ink-secondary"
          >Opis (opcjonalnie)</span
        >
        <input
          type="text"
          bind:value={newDescription}
          maxlength="160"
          placeholder="np. Heksagon z magnesem i wysokim reliefem"
          class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
      </label>

      <Switch
        label="Domyślny dla nowych tras"
        description="Będzie stosowany automatycznie przy otwarciu nowej trasy w Studio"
        bind:checked={newIsDefault}
      />
    {:else}
      <div class="flex flex-col gap-1.5">
        <span class="text-xs font-medium text-ink-secondary">
          Wybierz preset do nadpisania
        </span>
        <div class="flex max-h-48 flex-col gap-1 overflow-y-auto">
          {#each editablePresets as preset (preset.id)}
            <label
              class={[
                "flex cursor-pointer items-center gap-2 rounded-sm border px-2.5 py-2 transition-colors",
                overwriteTargetId === preset.id
                  ? "border-accent/55 bg-accent-soft/50"
                  : "border-line-subtle bg-elevated/50 hover:bg-elevated",
              ]}
            >
              <input
                type="radio"
                name="overwrite-preset"
                value={preset.id}
                bind:group={overwriteTargetId}
                class="accent-accent"
              />
              <div class="min-w-0 flex-1">
                <div class="truncate text-xs font-medium text-ink">
                  {preset.name}
                </div>
                <div class="truncate font-mono text-[10px] text-ink-muted">
                  {summarizePresetConfig(preset.config)}
                </div>
              </div>
            </label>
          {/each}
        </div>
      </div>
    {/if}

    <div
      class="rounded-sm border border-line-subtle bg-elevated/45 px-2.5 py-2 text-[11px] leading-relaxed text-ink-muted"
    >
      <div class="font-mono text-ink-secondary">
        {summarizePresetConfig(currentConfig)}
      </div>
      <div class="mt-0.5">
        Treść napisu oraz ręczny obrót i przesunięcie kadru pozostają przypisane
        indywidualnie do każdej trasy.
      </div>
    </div>

    {#if saveModalError}
      <p
        class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-2.5 py-1.5 text-xs text-danger"
      >
        {saveModalError}
      </p>
    {/if}
  </form>

  {#snippet footer()}
    <Button
      size="sm"
      variant="ghost"
      onclick={() => (open = false)}
      disabled={isSaving}
    >
      Anuluj
    </Button>
    <Button
      size="sm"
      variant="primary"
      type="submit"
      form="studio-preset-save-form"
      disabled={isSaving}
    >
      {isSaving
        ? "Zapisywanie..."
        : saveDialogMode === "new"
          ? "Zapisz preset"
          : "Nadpisz preset"}
    </Button>
  {/snippet}
</Modal>
