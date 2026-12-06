<script lang="ts">
  import { untrack } from "svelte";
  import { Button, Modal, Switch } from "@/shared/ui";
  import type { PresetConfig } from "../../model/presetConfig";
  import { summarizePresetConfig } from "./presetSummary";

  let {
    open = $bindable(false),
    defaultIsDefault = false,
    currentConfig,
    isSaving = false,
    onCreatePreset,
    onSaved,
  }: {
    open: boolean;
    defaultIsDefault?: boolean;
    currentConfig: PresetConfig;
    isSaving?: boolean;
    onCreatePreset: (payload: {
      name: string;
      description: string;
      is_default: boolean;
    }) => Promise<void>;
    onSaved: () => void;
  } = $props();

  let newName = $state("");
  let newDescription = $state("");
  let newIsDefault = $state(false);
  let saveModalError = $state<string | null>(null);

  let wasOpen = false;

  $effect(() => {
    if (!open) {
      wasOpen = false;
      return;
    }
    if (wasOpen) return;
    wasOpen = true;

    untrack(() => {
      newName = "";
      newDescription = "";
      newIsDefault = defaultIsDefault;
      saveModalError = null;
    });
  });

  async function handleSubmit(e: SubmitEvent) {
    e.preventDefault();
    saveModalError = null;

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
  }
</script>

<Modal bind:open title="Zapisz preset">
  <form
    id="studio-preset-save-form"
    onsubmit={handleSubmit}
    class="flex flex-col gap-3.5"
  >
    <label class="flex flex-col gap-1">
      <span class="text-xs font-medium text-ink-secondary">Nazwa</span>
      <input
        type="text"
        bind:value={newName}
        maxlength="64"
        required
        placeholder="np. Tatry 110 mm"
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    <label class="flex flex-col gap-1">
      <span class="text-xs font-medium text-ink-secondary">Opis</span>
      <input
        type="text"
        bind:value={newDescription}
        maxlength="160"
        placeholder="np. Heksagon z magnesem"
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink placeholder:text-ink-muted outline-none focus:border-accent"
      />
    </label>

    <Switch label="Domyślny dla nowych tras" bind:checked={newIsDefault} />

    <div
      class="rounded-sm border border-line-subtle bg-elevated/45 px-2.5 py-1.5 font-mono text-[11px] text-ink-secondary"
    >
      {summarizePresetConfig(currentConfig)}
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
      {isSaving ? "Zapisywanie..." : "Zapisz"}
    </Button>
  {/snippet}
</Modal>
