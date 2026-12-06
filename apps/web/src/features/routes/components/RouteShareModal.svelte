<script lang="ts">
  import { untrack } from "svelte";
  import { LoaderCircle, Trash2, UserPlus, Users } from "@lucide/svelte";
  import { subscribeRealtime } from "@/shared/api/realtimeClient";
  import { Badge, Button, Modal } from "@/shared/ui";
  import type { PeerUser } from "@/features/auth/api/authApi";
  import type {
    RouteShareEntry,
    RouteSharePermission,
    RouteSummary,
  } from "../api/routesApi";
  import { routeState } from "../state/routes.svelte";

  let {
    routeItem,
    onClose,
  }: {
    routeItem: RouteSummary | null;
    onClose: () => void;
  } = $props();

  let peers = $state<PeerUser[]>([]);
  let shares = $state<RouteShareEntry[]>([]);
  let selectedUserId = $state("");
  let selectedPermission = $state<RouteSharePermission>("editor");
  let isLoading = $state(false);
  let isSaving = $state(false);
  let error = $state<string | null>(null);
  let loadedRouteId: string | null = null;

  let availablePeers = $derived.by(() => {
    const sharedIds = new Set(shares.map((s) => s.user_id));
    return peers.filter((p) => !sharedIds.has(p.id));
  });

  $effect(() => {
    const id = routeItem?.id ?? null;
    if (!id) {
      loadedRouteId = null;
      error = null;
      return;
    }
    if (loadedRouteId !== id) {
      loadedRouteId = id;
      selectedPermission = "editor";
      void loadData(id);
    }

    return subscribeRealtime((frame) => {
      if (
        (frame.type === "route_changed" &&
          frame.route_id === id &&
          frame.kind === "shares") ||
        frame.type === "admin_users_changed" ||
        frame.type === "reconnected" ||
        frame.type === "resync"
      ) {
        void loadData(id, true);
      }
    });
  });

  $effect(() => {
    const peersNow = availablePeers;
    const currentSelected = untrack(() => selectedUserId);
    if (
      peersNow.length > 0 &&
      !peersNow.some((p) => p.id === currentSelected)
    ) {
      selectedUserId = peersNow[0].id;
    } else if (peersNow.length === 0 && currentSelected !== "") {
      selectedUserId = "";
    }
  });

  async function loadData(routeId: string, silent = false) {
    if (!silent) {
      isLoading = true;
      error = null;
    }
    try {
      const { peers: peerList, shares: shareList } =
        await routeState.loadShareDialogData(routeId);
      if (loadedRouteId !== routeId) return;
      peers = peerList;
      shares = shareList;
    } catch (err) {
      if (!silent) {
        error =
          err instanceof Error
            ? err.message
            : "Nie udało się pobrać listy udostępnień.";
      }
    } finally {
      if (!silent) isLoading = false;
    }
  }

  async function handleAddShare(e: SubmitEvent) {
    e.preventDefault();
    if (!routeItem || !selectedUserId || isSaving) return;
    isSaving = true;
    error = null;
    try {
      const created = await routeState.upsertShare(
        routeItem.id,
        selectedUserId,
        selectedPermission,
      );
      shares = [...shares.filter((s) => s.user_id !== created.user_id), created];
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się udostępnić trasy.";
    } finally {
      isSaving = false;
    }
  }

  async function handleChangePermission(
    entry: RouteShareEntry,
    next: RouteSharePermission,
  ) {
    if (!routeItem || isSaving || entry.permission === next) return;
    isSaving = true;
    error = null;
    try {
      const updated = await routeState.upsertShare(
        routeItem.id,
        entry.user_id,
        next,
      );
      shares = shares.map((s) => (s.user_id === updated.user_id ? updated : s));
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się zmienić uprawnień.";
    } finally {
      isSaving = false;
    }
  }

  async function handleRemoveShare(targetUserId: string) {
    if (!routeItem || isSaving) return;
    isSaving = true;
    error = null;
    try {
      await routeState.removeShare(routeItem.id, targetUserId);
      shares = shares.filter((s) => s.user_id !== targetUserId);
    } catch (err) {
      error =
        err instanceof Error ? err.message : "Nie udało się cofnąć dostępu.";
    } finally {
      isSaving = false;
    }
  }
</script>

<Modal
  open={routeItem !== null}
  title={routeItem ? `Udostępnij: ${routeItem.name}` : "Udostępnij trasę"}
  dismissible={!isSaving}
  {onClose}
>
  <div class="flex flex-col gap-4">
    <p class="m-0 text-xs leading-relaxed text-ink-muted">
      Udostępnij tę trasę znajomym mającym konto w Ridge. Z uprawnieniem
      <strong class="text-ink-secondary">Edycja i druk</strong> mogą wspólnie
      edytować ślad, zdjęcia i dziennik wydruków — ustawienia Studia 3D każda
      osoba zapisuje niezależnie dla siebie (tylko właściciel może usunąć
      oryginał).
    </p>

    {#if isLoading}
      <div class="flex items-center justify-center gap-2 py-5 text-xs text-ink-muted">
        <LoaderCircle size={15} class="animate-spin text-accent" />
        <span>Wczytywanie użytkowników...</span>
      </div>
    {:else}
      <form onsubmit={handleAddShare} class="flex flex-col gap-2.5">
        {#if availablePeers.length > 0}
          <div class="grid grid-cols-1 gap-2 sm:grid-cols-[1fr_auto]">
            <select
              bind:value={selectedUserId}
              disabled={isSaving}
              aria-label="Wybierz użytkownika"
              class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-xs text-ink outline-none focus:border-accent"
            >
              {#each availablePeers as peer (peer.id)}
                <option value={peer.id} class="bg-surface">
                  {peer.display_name || peer.username} (@{peer.username})
                </option>
              {/each}
            </select>

            <select
              bind:value={selectedPermission}
              disabled={isSaving}
              aria-label="Poziom dostępu"
              class="h-9 rounded-sm border border-line bg-elevated px-2.5 text-xs text-ink outline-none focus:border-accent"
            >
              <option value="editor" class="bg-surface">Edycja i druk</option>
              <option value="viewer" class="bg-surface">Podgląd i druk</option>
            </select>
          </div>

          <Button
            type="submit"
            size="sm"
            variant="primary"
            disabled={isSaving || !selectedUserId}
          >
            <UserPlus size={14} />
            <span>{isSaving ? "Zapisywanie..." : "Dodaj dostęp"}</span>
          </Button>
        {:else if peers.length === 0}
          <div
            class="rounded-sm border border-line-subtle bg-elevated/40 px-3 py-2.5 text-xs text-ink-muted"
          >
            Brak innych aktywnych użytkowników w Ridge. Gdy znajomy zaloguje się
            przez SSO, pojawi się na tej liście.
          </div>
        {:else}
          <div
            class="rounded-sm border border-line-subtle bg-elevated/40 px-3 py-2 text-xs text-ink-muted"
          >
            Wszyscy aktywni użytkownicy mają już dostęp do tej trasy.
          </div>
        {/if}
      </form>

      <div class="flex flex-col gap-2 border-t border-line-subtle pt-3">
        <div class="flex items-center justify-between">
          <span
            class="inline-flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-ink-muted"
          >
            <Users size={12} />
            <span>Osoby z dostępem</span>
          </span>
          <Badge tone="neutral">{shares.length}</Badge>
        </div>

        {#if shares.length === 0}
          <p class="m-0 py-2 text-xs text-ink-muted">
            Ta trasa jest obecnie prywatna (widoczna tylko dla Ciebie).
          </p>
        {:else}
          <ul class="m-0 flex list-none flex-col gap-1.5 p-0">
            {#each shares as entry (entry.user_id)}
              <li
                class="flex items-center justify-between gap-2 rounded-sm border border-line-subtle bg-elevated/45 px-2.5 py-2"
              >
                <div class="min-w-0 flex-1">
                  <div class="truncate text-xs font-medium text-ink">
                    {entry.display_name || entry.username}
                  </div>
                  <div class="truncate font-mono text-[10px] text-ink-muted">
                    @{entry.username}
                  </div>
                </div>

                <div class="flex shrink-0 items-center gap-1.5">
                  <select
                    value={entry.permission}
                    disabled={isSaving}
                    aria-label={`Uprawnienia dla ${entry.username}`}
                    onchange={(e) =>
                      void handleChangePermission(
                        entry,
                        (e.currentTarget as HTMLSelectElement)
                          .value as RouteSharePermission,
                      )}
                    class="h-7 rounded-sm border border-line bg-surface px-2 text-[11px] text-ink outline-none focus:border-accent"
                  >
                    <option value="editor" class="bg-surface">Edycja i druk</option>
                    <option value="viewer" class="bg-surface">Podgląd i druk</option>
                  </select>

                  <button
                    type="button"
                    onclick={() => void handleRemoveShare(entry.user_id)}
                    disabled={isSaving}
                    title="Cofnij dostęp"
                    aria-label={`Cofnij dostęp dla ${entry.username}`}
                    class="flex h-7 w-7 cursor-pointer items-center justify-center rounded-sm text-ink-muted hover:bg-danger-soft hover:text-danger disabled:opacity-40"
                  >
                    <Trash2 size={13} />
                  </button>
                </div>
              </li>
            {/each}
          </ul>
        {/if}
      </div>
    {/if}

    {#if error}
      <p
        class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
      >
        {error}
      </p>
    {/if}
  </div>

  {#snippet footer()}
    <Button
      size="sm"
      variant="secondary"
      onclick={onClose}
      disabled={isSaving}
    >
      Zamknij
    </Button>
  {/snippet}
</Modal>
