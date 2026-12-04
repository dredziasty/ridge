<script lang="ts">
  import { LogOut, RefreshCw, Shield, Users } from "@lucide/svelte";
  import { Badge, Button, Switch } from "@/shared/ui";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { formatDateTime } from "../lib/formatters";
  import { adminState } from "../state/admin.svelte";

  let userActionError = $state("");

  async function handleToggleUserActive(userId: string, next: boolean) {
    userActionError = "";
    try {
      await adminState.setUserActive(userId, next);
    } catch (err) {
      userActionError =
        err instanceof Error
          ? err.message
          : "Nie udało się zmienić statusu konta";
    }
  }

  async function handleRevokeSessions(userId: string) {
    userActionError = "";
    try {
      await adminState.revokeUserSessions(userId);
    } catch (err) {
      userActionError =
        err instanceof Error ? err.message : "Nie udało się wylogować sesji";
    }
  }
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center justify-between gap-2">
    <div class="flex items-center gap-2">
      <Users size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">
        Użytkownicy (SSO / OIDC)
      </h2>
    </div>
    <div class="flex items-center gap-2">
      <Badge>{adminState.users.length}</Badge>
      <Button
        size="sm"
        variant="ghost"
        onclick={() => void adminState.loadUsers()}
        disabled={adminState.usersLoading}
      >
        <RefreshCw
          size={13}
          class={adminState.usersLoading ? "animate-spin" : ""}
        />
      </Button>
    </div>
  </div>

  <p class="m-0 text-xs leading-relaxed text-ink-muted">
    Konta są tworzone automatycznie przy pierwszym logowaniu przez serwer SSO.
    Nowych znajomych, akceptację rejestracji, linki zaproszeń i grupy dostępu
    zarządzaj w panelu SSO. Tutaj możesz lokalnie zablokować konto w Ridge lub
    natychmiast wylogować jego sesje.
  </p>

  {#if userActionError}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      {userActionError}
    </p>
  {/if}

  {#if adminState.usersError}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      {adminState.usersError}
    </p>
  {:else if adminState.users.length === 0}
    <p class="m-0 text-xs text-ink-muted">
      {adminState.usersLoading
        ? "Wczytywanie użytkowników..."
        : "Brak zsynchronizowanych użytkowników."}
    </p>
  {:else}
    <ul class="m-0 flex list-none flex-col gap-2 p-0">
      {#each adminState.users as user (user.id)}
        {@const isSelf = authState.user?.id === user.id}
        <li
          class={[
            "flex flex-wrap items-center justify-between gap-3 rounded-md border border-line-subtle bg-elevated/45 px-3.5 py-2.5",
            !user.is_active && "opacity-55",
          ]}
        >
          <div class="min-w-0 flex-1">
            <div class="flex flex-wrap items-center gap-2">
              <strong class="text-[13px] font-medium text-ink">
                {user.display_name || user.username}
              </strong>
              <code class="font-mono text-[11px] text-ink-muted">
                @{user.username}
              </code>
              {#if user.role === "admin"}
                <Badge tone="accent">
                  <Shield size={10} />
                  Admin
                </Badge>
              {:else}
                <Badge tone="neutral">User</Badge>
              {/if}
              {#if isSelf}
                <Badge tone="success">Ty</Badge>
              {/if}
              {#if !user.is_active}
                <Badge tone="danger">Zablokowany</Badge>
              {/if}
            </div>
            <div
              class="mt-1 flex flex-wrap gap-x-3 gap-y-0.5 font-mono text-[11px] text-ink-muted"
            >
              <span>Trasy: {user.route_count}</span>
              <span>Sesje: {user.active_sessions}</span>
              <span>Ostatnio: {formatDateTime(user.last_login_at)}</span>
            </div>
          </div>

          <div class="flex shrink-0 items-center gap-2">
            <Button
              size="sm"
              variant="ghost"
              disabled={user.active_sessions === 0}
              onclick={() => void handleRevokeSessions(user.id)}
              title="Wyloguj wszystkie aktywne sesje tego użytkownika"
            >
              <LogOut size={13} />
              <span>Wyloguj</span>
            </Button>
            {#if !isSelf}
              <Switch
                checked={user.is_active}
                onchange={(next) => void handleToggleUserActive(user.id, next)}
              />
            {/if}
          </div>
        </li>
      {/each}
    </ul>
  {/if}
</section>
