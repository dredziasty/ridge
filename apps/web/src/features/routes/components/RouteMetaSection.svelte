<script lang="ts">
  import { Check, Plus, Tag, X } from "@lucide/svelte";
  import { Button, Switch } from "@/shared/ui";
  import type { RouteSummary } from "../api/routesApi";
  import { routeState, SUGGESTED_ROUTE_TAGS } from "../state/routes.svelte";

  let {
    routeItem,
    canEdit,
    plannedForPrint = $bindable(false),
    isSavingMeta = $bindable(false),
    onRouteUpdated,
  }: {
    routeItem: RouteSummary;
    canEdit: boolean;
    plannedForPrint: boolean;
    isSavingMeta: boolean;
    onRouteUpdated: (updated: RouteSummary) => void;
  } = $props();

  let nameInput = $state("");
  let tripDateInput = $state("");
  let tags = $state<string[]>([]);
  let tagDraft = $state("");
  let syncedRouteId: string | null = null;

  $effect(() => {
    if (syncedRouteId === routeItem.id) return;
    syncedRouteId = routeItem.id;
    nameInput = routeItem.name;
    tripDateInput = routeItem.trip_date ?? "";
    tags = [...(routeItem.tags ?? [])];
    tagDraft = "";
    plannedForPrint = Boolean(routeItem.planned_for_print);
  });

  let suggestionTags = $derived.by(() => {
    const existing = new Set(tags.map((t) => t.toLowerCase()));
    const pool = new Set<string>([
      ...routeState.availableTags.map((t) => t.tag),
      ...SUGGESTED_ROUTE_TAGS,
    ]);
    return Array.from(pool).filter((t) => !existing.has(t.toLowerCase()));
  });

  function addTag(raw: string) {
    const clean = raw.trim().slice(0, 32);
    if (!clean) return;
    if (tags.some((t) => t.toLowerCase() === clean.toLowerCase())) {
      tagDraft = "";
      return;
    }
    if (tags.length >= 16) return;
    tags = [...tags, clean];
    tagDraft = "";
  }

  function removeTag(tag: string) {
    tags = tags.filter((t) => t !== tag);
  }

  function handleTagKeyDown(e: KeyboardEvent) {
    if (e.key === "Enter" || e.key === ",") {
      e.preventDefault();
      addTag(tagDraft);
    }
  }

  async function saveMeta(e: SubmitEvent) {
    e.preventDefault();
    if (isSavingMeta || !nameInput.trim()) return;
    if (tagDraft.trim()) addTag(tagDraft);

    isSavingMeta = true;
    try {
      const updated = await routeState.updateRouteMeta(routeItem.id, {
        name: nameInput.trim(),
        tags,
        planned_for_print: plannedForPrint,
        trip_date: tripDateInput.trim() || null,
      });
      if (updated) onRouteUpdated(updated);
    } finally {
      isSavingMeta = false;
    }
  }
</script>

<form onsubmit={saveMeta} class="flex flex-col gap-3">
  {#if !canEdit}
    <p
      class="m-0 rounded-sm border border-info/35 bg-info-soft px-3 py-2 text-xs text-info"
    >
      Trasa udostępniona w trybie podglądu — metadane i dziennik wydruków są
      tylko do odczytu.
    </p>
  {/if}
  <label class="flex flex-col gap-1">
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Nazwa trasy
    </span>
    <input
      type="text"
      bind:value={nameInput}
      required
      disabled={isSavingMeta || !canEdit}
      class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent disabled:opacity-60"
    />
  </label>

  <label class="flex flex-col gap-1">
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Data wycieczki (opcjonalnie)
    </span>
    <div class="flex items-center gap-1.5">
      <input
        type="date"
        bind:value={tripDateInput}
        disabled={isSavingMeta || !canEdit}
        class="h-8 flex-1 rounded-sm border border-line bg-elevated px-2.5 text-xs text-ink outline-none focus:border-accent disabled:opacity-60"
      />
      {#if canEdit && tripDateInput}
        <Button
          type="button"
          size="sm"
          variant="ghost"
          disabled={isSavingMeta}
          onclick={() => (tripDateInput = "")}
          title="Wyczyść datę wycieczki"
        >
          <X size={13} />
        </Button>
      {/if}
    </div>
  </label>

  <div class="flex flex-col gap-1.5">
    <span
      class="text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
    >
      Pasmo / tagi
    </span>
    <div class="flex flex-wrap gap-1.5">
      {#each tags as tag (tag)}
        <span
          class="inline-flex items-center gap-1 rounded-sm border border-accent/40 bg-accent-soft px-2 py-0.5 text-[11px] font-medium text-accent"
        >
          <Tag size={10} />
          <span>{tag}</span>
          {#if canEdit}
            <button
              type="button"
              onclick={() => removeTag(tag)}
              aria-label={`Usuń tag ${tag}`}
              class="ml-0.5 rounded-xs hover:text-ink cursor-pointer"
            >
              <X size={11} />
            </button>
          {/if}
        </span>
      {/each}
    </div>

    {#if canEdit}
      <div class="flex gap-1.5">
        <input
          type="text"
          bind:value={tagDraft}
          onkeydown={handleTagKeyDown}
          placeholder="Dodaj tag (np. Tatry, KGP)..."
          maxlength={32}
          class="h-8 flex-1 rounded-sm border border-line bg-elevated px-2.5 text-xs text-ink placeholder:text-ink-muted outline-none focus:border-accent"
        />
        <Button
          type="button"
          size="sm"
          variant="secondary"
          disabled={!tagDraft.trim()}
          onclick={() => addTag(tagDraft)}
        >
          <Plus size={13} />
          <span>Dodaj</span>
        </Button>
      </div>

      {#if suggestionTags.length > 0}
        <div class="flex flex-wrap gap-1 pt-0.5">
          {#each suggestionTags.slice(0, 8) as sugg (sugg)}
            <button
              type="button"
              onclick={() => addTag(sugg)}
              class="rounded-sm border border-line-subtle bg-elevated/60 px-1.5 py-0.5 text-[10px] text-ink-muted hover:border-line hover:text-ink cursor-pointer"
            >
              + {sugg}
            </button>
          {/each}
        </div>
      {/if}
    {/if}
  </div>

  {#if canEdit}
    <div class="rounded-md border border-line-subtle bg-elevated/45 px-3 py-2">
      <Switch
        label="Oznacz jako „Do wydruku”"
        description="Niezależne od wykonanych już wydruków (np. gdy planujesz drugi prezent)"
        bind:checked={plannedForPrint}
      />
    </div>

    <div class="flex justify-end">
      <Button
        type="submit"
        size="sm"
        variant="primary"
        disabled={isSavingMeta || !nameInput.trim()}
      >
        <Check size={13} />
        <span>{isSavingMeta ? "Zapisywanie..." : "Zapisz metadane"}</span>
      </Button>
    </div>
  {/if}
</form>
