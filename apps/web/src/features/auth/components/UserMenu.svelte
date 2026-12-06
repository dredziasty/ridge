<script lang="ts">
  import { LogOut, Shield, User } from "@lucide/svelte";
  import { Badge, Button, Popover } from "@/shared/ui";
  import { authState } from "../state/auth.svelte";

  let open = $state(false);

  const label = $derived(
    authState.user?.display_name?.trim() || authState.user?.username || "Konto",
  );

  async function handleLogout() {
    open = false;
    await authState.logout();
  }
</script>

{#if authState.user}
  <Popover
    bind:open
    align="right"
    side="bottom"
    panelClass="w-56 p-2"
  >
    {#snippet trigger()}
      <Button
        size="icon"
        variant="ghost"
        onclick={() => (open = !open)}
        title={`Konto: ${label}`}
        aria-label="Menu konta"
        class="h-8 w-8"
      >
        <User size={15} />
      </Button>
    {/snippet}

    <div class="flex flex-col gap-2">
      <div class="flex flex-col gap-1 border-b border-line-subtle px-2 pb-2">
        <div class="flex items-center justify-between gap-2">
          <span class="truncate text-xs font-semibold text-ink">{label}</span>
          {#if authState.isAdmin}
            <Badge tone="accent">
              <Shield size={10} />
              Administrator
            </Badge>
          {:else}
            <Badge tone="neutral">Użytkownik</Badge>
          {/if}
        </div>
        <span class="truncate font-mono text-[11px] text-ink-muted">
          @{authState.user.username}
        </span>
      </div>

      <div class="flex flex-col gap-1">
        <button
          type="button"
          onclick={handleLogout}
          disabled={authState.isBusy}
          class="flex w-full cursor-pointer items-center gap-2 rounded-sm px-2 py-1.5 text-left text-xs text-ink-secondary transition-colors hover:bg-elevated hover:text-ink disabled:opacity-50"
        >
          <LogOut size={13} />
          <span>Wyloguj</span>
        </button>
      </div>
    </div>
  </Popover>
{/if}
