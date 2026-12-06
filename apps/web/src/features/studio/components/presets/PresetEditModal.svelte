<script lang="ts">
  import { untrack } from "svelte";
  import { Button, Modal, Switch } from "@/shared/ui";
  import type { StudioPreset } from "../../model/presetConfig";

  let {
    open = $bindable(false),
    preset,
    isSaving = false,
    onUpdatePresetMeta,
  }: {
    open: boolean;
    preset: StudioPreset | null;
    isSaving?: boolean;
    onUpdatePresetMeta: (
      id: string,
      meta: { name?: string; description?: string; is_default?: boolean },
    ) => Promise<void>;
  } = $props();

  let editName = $state("");
  let editDescription = $state("");
  let editIsDefault = $state(false);
  let editModalError = $state<string | null>(null);

  let initializedForId: string | null = null;

  $effect(() => {
    const id = open && preset ? preset.id : null;
    if (!id) {
      initializedForId = null;
      return;
    }
    if (initializedForId === id) return;
    initializedForId = id;

    untrack(() => {
      if (!preset) return;
      editName = preset.name;
      editDescription = preset.description;
      editIsDefault = preset.is_default;
      editModalError = null;
    });
  });

  async function handleSubmit(e: SubmitEvent) {
    e.preventDefault();
    if (!preset) return;
    editModalError = null;

    const trimmed = editName.trim();
    if (!trimmed) {
      editModalError = "Nazwa presetu nie może być pusta.";
      return;
    }

    try {
      await onUpdatePresetMeta(preset.id, {
        name: trimmed,
        description: editDescription.trim(),
        is_default: editIsDefault,
      });
      open = false;
    } catch (err) {
      editModalError =
        err instanceof Error ? err.message : "Nie udało się zapisać zmian.";
    }
  }
</script>

<Modal bind:open title="Edytuj preset">
  <form
    id="studio-preset-edit-form"
    onsubmit={handleSubmit}
    class="flex flex-col gap-3.5"
  >
    <label class="flex flex-col gap-1">
      <span class="text-xs font-medium text-ink-secondary">Nazwa presetu</span>
      <input
        type="text"
        bind:value={editName}
        maxlength="64"
        required
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent"
      />
    </label>

    <label class="flex flex-col gap-1">
      <span class="text-xs font-medium text-ink-secondary"
        >Opis (opcjonalnie)</span
      >
      <input
        type="text"
        bind:value={editDescription}
        maxlength="160"
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent"
      />
    </label>

    <Switch
      label="Domyślny dla nowych tras"
      description="Ładowany automatycznie dla tras bez własnej konfiguracji Studia"
      bind:checked={editIsDefault}
    />

    {#if editModalError}
      <p
        class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-2.5 py-1.5 text-xs text-danger"
      >
        {editModalError}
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
      form="studio-preset-edit-form"
      disabled={isSaving}
    >
      {isSaving ? "Zapisywanie..." : "Zapisz zmiany"}
    </Button>
  {/snippet}
</Modal>
