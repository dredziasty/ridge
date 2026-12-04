<script lang="ts">
  import { onDestroy } from "svelte";
  import {
    Car,
    Clock,
    Compass,
    Home,
    LoaderCircle,
    MapPin,
    Mountain,
    Plus,
    Search,
    Trees,
    Waves,
    X,
  } from "@lucide/svelte";
  import { routeState } from "@/features/routes/state/routes.svelte";
  import type { PlaceResult } from "../api/placesApi";
  import {
    PLACE_KIND_LABELS,
    PlaceSearchController,
  } from "../state/placeSearch.svelte";

  let { class: className = "" }: { class?: string } = $props();

  const search = new PlaceSearchController();

  let rootEl: HTMLDivElement | undefined = $state();
  let inputEl: HTMLInputElement | undefined = $state();

  onDestroy(() => search.cancelPending());

  $effect(() => {
    search.clampActiveIdx();
  });

  $effect(() => {
    const onPointerDown = (e: PointerEvent) => {
      if (rootEl && !rootEl.contains(e.target as Node)) {
        search.open = false;
      }
    };

    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        search.open = true;
        search.activeIdx = 0;
        inputEl?.focus();
        inputEl?.select();
      }
    };

    document.addEventListener("pointerdown", onPointerDown);
    window.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("pointerdown", onPointerDown);
      window.removeEventListener("keydown", onKeyDown);
    };
  });

  function addPlaceAsWaypoint(place: PlaceResult, e: MouseEvent) {
    e.stopPropagation();
    search.selectPlace(place);
    void routeState.addPoint([place.lon, place.lat]);
  }

  function handleInputKeyDown(e: KeyboardEvent) {
    if (e.key === "Escape") {
      search.open = false;
      inputEl?.blur();
      return;
    }
    if (!search.showDropdown || search.visibleItems.length === 0) return;

    if (e.key === "ArrowDown") {
      e.preventDefault();
      search.moveSelection(1);
    } else if (e.key === "ArrowUp") {
      e.preventDefault();
      search.moveSelection(-1);
    } else if (e.key === "Enter") {
      e.preventDefault();
      const target = search.visibleItems[search.activeIdx];
      if (target) search.selectPlace(target);
    }
  }
</script>

<div
  bind:this={rootEl}
  class={["pointer-events-auto relative w-[min(320px,calc(100vw-240px))]", className]}
>
  <div
    class="relative flex h-10 items-center rounded-md border border-line bg-glass shadow-panel backdrop-blur-md focus-within:border-accent"
  >
    <Search
      size={14}
      class="pointer-events-none absolute left-3 text-ink-muted"
    />
    <input
      bind:this={inputEl}
      type="text"
      value={search.query}
      onfocus={() => {
        search.open = true;
        search.activeIdx = 0;
      }}
      oninput={(e) => {
        search.open = true;
        search.syncQuery(e.currentTarget.value);
      }}
      onkeydown={handleInputKeyDown}
      placeholder="Szukaj szczytu, schroniska, miejsca..."
      aria-label="Szukaj szczytu lub miejsca na mapie"
      class="h-full w-full bg-transparent pr-14 pl-9 text-xs text-ink placeholder:text-ink-muted outline-none"
    />

    <div class="absolute right-2 flex items-center gap-1">
      {#if search.loading}
        <LoaderCircle size={13} class="animate-spin text-accent" />
      {:else if search.query}
        <button
          type="button"
          onclick={() => {
            search.clearSearch();
            inputEl?.focus();
          }}
          title="Wyczyść"
          aria-label="Wyczyść wyszukiwanie"
          class="flex h-6 w-6 items-center justify-center rounded-sm text-ink-muted hover:bg-elevated hover:text-ink cursor-pointer"
        >
          <X size={13} />
        </button>
      {:else}
        <kbd
          class="hidden rounded-sm border border-line-subtle bg-elevated/80 px-1.5 py-0.5 font-mono text-[10px] text-ink-muted lg:inline"
        >
          Ctrl K
        </kbd>
      {/if}
    </div>
  </div>

  {#if search.showDropdown}
    <div
      class="absolute top-full right-0 left-0 mt-1.5 overflow-hidden rounded-md border border-line bg-glass shadow-popover backdrop-blur-md"
    >
      {#if search.showingRecent}
        <div
          class="flex items-center justify-between border-b border-line-subtle px-2.5 py-1.5"
        >
          <span
            class="inline-flex items-center gap-1.5 text-[10px] font-semibold uppercase tracking-wider text-ink-muted"
          >
            <Clock size={11} />
            <span>Ostatnie wyszukiwania</span>
          </span>
          <button
            type="button"
            onclick={(e) => {
              e.stopPropagation();
              search.clearAllRecent();
            }}
            class="rounded-sm px-1.5 py-0.5 text-[10px] font-medium text-ink-muted transition-colors hover:bg-elevated hover:text-ink cursor-pointer"
          >
            Wyczyść
          </button>
        </div>
      {/if}

      {#if !search.showingRecent && !search.indexed}
        <div class="px-3 py-2.5 text-[11px] leading-relaxed text-ink-muted">
          Indeks miejsc jest pusty. Uruchom
          <code class="rounded-sm bg-elevated px-1 py-0.5 text-ink">
            just import-places
          </code>
          aby zaimportować szczyty i miejscowości z OSM PBF.
        </div>
      {:else if !search.showingRecent && search.visibleItems.length === 0 && !search.loading}
        <div class="px-3 py-2.5 text-xs text-ink-muted">
          Brak wyników dla „{search.trimmedQuery}”.
        </div>
      {:else if search.visibleItems.length > 0}
        <ul class="m-0 flex max-h-72 list-none flex-col overflow-y-auto p-1">
          {#each search.visibleItems as place, idx (place.id)}
            {@const isHighlighted = idx === search.activeIdx}
            <li>
              <div
                role="button"
                tabindex="0"
                onclick={() => search.selectPlace(place)}
                onkeydown={(e) => {
                  if (e.key === "Enter" || e.key === " ") {
                    e.preventDefault();
                    search.selectPlace(place);
                  }
                }}
                onmouseenter={() => (search.activeIdx = idx)}
                class={[
                  "flex items-center justify-between gap-2 rounded-sm px-2 py-1.5 text-left transition-colors cursor-pointer",
                  isHighlighted
                    ? "bg-elevated text-ink"
                    : "text-ink-secondary hover:bg-elevated/60",
                ]}
              >
                <div class="flex min-w-0 items-center gap-2">
                  <span class="shrink-0 text-accent">
                    {#if place.kind === "peak" || place.kind === "ridge"}
                      <Mountain size={14} />
                    {:else if place.kind === "saddle"}
                      <Compass size={14} />
                    {:else if place.kind === "hut"}
                      <Home size={14} />
                    {:else if place.kind === "lake"}
                      <Waves size={14} />
                    {:else if place.kind === "valley"}
                      <Trees size={14} />
                    {:else if place.kind === "parking"}
                      <Car size={14} />
                    {:else}
                      <MapPin size={14} />
                    {/if}
                  </span>
                  <div class="min-w-0">
                    <div class="truncate text-xs font-medium text-ink">
                      {place.name}
                      {#if place.alt_name}
                        <span class="font-normal text-ink-muted">
                          ({place.alt_name})
                        </span>
                      {/if}
                    </div>
                    <div class="flex items-center gap-1.5 text-[10px] text-ink-muted">
                      <span>{PLACE_KIND_LABELS[place.kind] ?? place.kind}</span>
                      {#if place.elevation_m !== null}
                        <span class="font-mono tabular-nums text-ink-secondary">
                          · {place.elevation_m} m n.p.m.
                        </span>
                      {/if}
                    </div>
                  </div>
                </div>

                <div class="flex shrink-0 items-center gap-0.5">
                  <button
                    type="button"
                    onclick={(e) => addPlaceAsWaypoint(place, e)}
                    title="Dodaj jako punkt trasy"
                    aria-label={`Dodaj ${place.name} jako punkt trasy`}
                    class="flex h-6 w-6 items-center justify-center rounded-sm text-ink-muted hover:bg-accent-soft hover:text-accent cursor-pointer"
                  >
                    <Plus size={13} />
                  </button>
                  {#if search.showingRecent}
                    <button
                      type="button"
                      onclick={(e) => {
                        e.stopPropagation();
                        search.removeRecent(place.id);
                      }}
                      title="Usuń z ostatnich"
                      aria-label={`Usuń ${place.name} z ostatnich wyszukiwań`}
                      class="flex h-6 w-6 items-center justify-center rounded-sm text-ink-muted hover:bg-hover hover:text-ink cursor-pointer"
                    >
                      <X size={12} />
                    </button>
                  {/if}
                </div>
              </div>
            </li>
          {/each}
        </ul>
      {/if}
    </div>
  {/if}
</div>
