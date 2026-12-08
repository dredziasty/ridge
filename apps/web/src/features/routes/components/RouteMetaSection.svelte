<script lang="ts">
  import { untrack } from "svelte";
  import { Check, Plus, Tag, X } from "@lucide/svelte";
  import { Button, Chip, InputField, Pressable, Switch } from "@/shared/ui";
  import type { RouteSummary } from "../api/routesApi";
  import { routeState, SUGGESTED_ROUTE_TAGS } from "../state/routes.svelte";

  let {
    routeItem,
    canEdit,
    plannedForPrint = $bindable(false),
    isSavingMeta = $bindable(false),
  }: {
    routeItem: RouteSummary;
    canEdit: boolean;
    plannedForPrint: boolean;
    isSavingMeta: boolean;
  } = $props();

  let nameInput = $state("");
  let tripDateInput = $state("");
  let tags = $state<string[]>([]);
  let tagDraft = $state("");
  let savedFeedback = $state(false);
  let savedTimer: ReturnType<typeof setTimeout> | null = null;
  let excludeFromStats = $state(false);
  let isSavingStats = $state(false);
  let statsSavedFeedback = $state(false);
  let statsSavedTimer: ReturnType<typeof setTimeout> | null = null;
  let syncedRouteId: string | null = null;
  let baseline = {
    name: "",
    tripDate: "",
    tagsKey: "",
    planned: false,
  };

  function syncFromRoute(item: RouteSummary) {
    const nextTripDate = item.trip_date ?? "";
    const nextTags = [...(item.tags ?? [])];
    const nextPlanned = Boolean(item.planned_for_print);
    nameInput = item.name;
    tripDateInput = nextTripDate;
    tags = nextTags;
    tagDraft = "";
    plannedForPrint = nextPlanned;
    baseline = {
      name: item.name,
      tripDate: nextTripDate,
      tagsKey: nextTags.join("\0"),
      planned: nextPlanned,
    };
  }

  $effect(() => {
    // Track only incoming routeItem fields; read/write local form state untracked.
    const item = routeItem;
    const _key = `${item.id}\0${item.name}\0${item.trip_date ?? ""}\0${(item.tags ?? []).join("\0")}\0${Boolean(item.planned_for_print)}`;
    void _key;

    untrack(() => {
      const isRouteSwitch = syncedRouteId !== item.id;
      const isLocallyDirty =
        nameInput !== baseline.name ||
        tripDateInput !== baseline.tripDate ||
        tags.join("\0") !== baseline.tagsKey ||
        plannedForPrint !== baseline.planned ||
        tagDraft.trim().length > 0;

      if (isRouteSwitch || !isLocallyDirty) {
        syncedRouteId = item.id;
        syncFromRoute(item);
      }
    });
  });

  $effect(() => {
    const excluded = Boolean(routeItem.exclude_from_stats);
    const _routeId = routeItem.id;
    void _routeId;
    untrack(() => {
      if (!isSavingStats) {
        excludeFromStats = excluded;
      }
    });
  });

  $effect(() => {
    return () => {
      if (savedTimer) clearTimeout(savedTimer);
      if (statsSavedTimer) clearTimeout(statsSavedTimer);
    };
  });

  async function handleStatsExclusionChange(next: boolean) {
    if (isSavingStats) return;
    isSavingStats = true;
    try {
      const updated = await routeState.setExcludeFromStats(routeItem.id, next);
      if (updated) {
        excludeFromStats = updated.exclude_from_stats;
        statsSavedFeedback = true;
        if (statsSavedTimer) clearTimeout(statsSavedTimer);
        statsSavedTimer = setTimeout(() => {
          statsSavedFeedback = false;
          statsSavedTimer = null;
        }, 2000);
      } else {
        excludeFromStats = Boolean(routeItem.exclude_from_stats);
      }
    } finally {
      isSavingStats = false;
    }
  }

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
      if (updated) {
        syncFromRoute(updated);
        savedFeedback = true;
        if (savedTimer) clearTimeout(savedTimer);
        savedTimer = setTimeout(() => {
          savedFeedback = false;
          savedTimer = null;
        }, 2000);
      }
    } finally {
      isSavingMeta = false;
    }
  }
</script>

{#snippet clearTripDate()}
  <Button
    variant="ghost"
    size="icon-xs"
    disabled={isSavingMeta}
    onclick={() => (tripDateInput = "")}
    title="Wyczyść datę wycieczki"
    aria-label="Wyczyść datę wycieczki"
    class="text-ink-muted hover:bg-hover"
  >
    <X size={13} />
  </Button>
{/snippet}

<div class="flex flex-col gap-4">
<form onsubmit={saveMeta} class="flex flex-col gap-3">
  {#if !canEdit}
    <p
      class="m-0 rounded-sm border border-info/35 bg-info-soft px-3 py-2 text-xs text-info"
    >
      Trasa tylko do odczytu.
    </p>
  {/if}
  <InputField
    label="Nazwa trasy"
    bind:value={nameInput}
    required
    disabled={isSavingMeta || !canEdit}
  />

  <InputField
    label="Data wycieczki"
    type="date"
    bind:value={tripDateInput}
    disabled={isSavingMeta || !canEdit}
    trailing={canEdit && tripDateInput ? clearTripDate : undefined}
  />

  <div class="flex flex-col gap-1.5">
    <span class="text-xs font-medium text-ink-secondary">Tagi</span>
    <div class="flex flex-wrap gap-1.5">
      {#each tags as tag (tag)}
        <span
          class="inline-flex items-center gap-1 rounded-sm border border-accent/40 bg-accent-soft px-2 py-0.5 text-[11px] font-medium text-accent"
        >
          <Tag size={10} />
          <span>{tag}</span>
          {#if canEdit}
            <Pressable
              onclick={() => removeTag(tag)}
              aria-label={`Usuń tag ${tag}`}
              class="ml-0.5 inline-flex items-center justify-center rounded-xs hover:text-ink"
            >
              <X size={11} />
            </Pressable>
          {/if}
        </span>
      {/each}
    </div>

    {#if canEdit}
      <div class="flex items-center gap-1.5">
        <InputField
          size="sm"
          bind:value={tagDraft}
          onkeydown={handleTagKeyDown}
          placeholder="Dodaj tag (np. Tatry, KGP)..."
          aria-label="Dodaj tag"
          maxlength={32}
          class="min-w-0 flex-1"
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
            <Chip
              size="xs"
              onclick={() => addTag(sugg)}
              class="bg-elevated/60 text-ink-muted"
            >
              + {sugg}
            </Chip>
          {/each}
        </div>
      {/if}
    {/if}
  </div>

  {#if canEdit}
    <div class="rounded-md border border-line-subtle bg-elevated/45 px-3 py-2">
      <Switch label="Do wydruku" bind:checked={plannedForPrint} />
    </div>

    <div class="flex items-center justify-end gap-2">
      {#if savedFeedback}
        <span class="text-xs text-emerald-400">Zapisano</span>
      {/if}
      <Button
        type="submit"
        size="sm"
        variant="primary"
        disabled={isSavingMeta || !nameInput.trim()}
      >
        <Check size={13} />
        <span>{isSavingMeta ? "Zapisywanie..." : "Zapisz"}</span>
      </Button>
    </div>
  {/if}
</form>

<div class="flex flex-col gap-1.5 border-t border-line-subtle pt-3">
  <div class="flex items-center justify-between gap-2">
    <span class="text-xs font-medium text-ink-secondary">Statystyki</span>
    {#if statsSavedFeedback}
      <span class="text-[11px] text-emerald-400">Zapisano</span>
    {/if}
  </div>
  <div class="rounded-md border border-line-subtle bg-elevated/45 px-3 py-2">
    <Switch
      label="Wyłącz ze statystyk"
      description="Nie wliczaj tej trasy do Twoich statystyk (dystans, przewyższenia, rekordy)."
      bind:checked={excludeFromStats}
      disabled={isSavingStats}
      onchange={handleStatsExclusionChange}
    />
  </div>
</div>
</div>
