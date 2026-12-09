<script lang="ts">
  import { LogOut, Shield, Smartphone, User } from "@lucide/svelte";
  import { navigateTo, preloadRoute } from "@/shared/navigation";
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
        <Button
          variant="ghost"
          size="sm"
          fullWidth
          onclick={() => {
            open = false;
            void navigateTo("/app");
          }}
          onpointerenter={() => void preloadRoute("/app")}
          class="justify-start px-2"
        >
          <Smartphone size={13} />
          <span>Aplikacja na Androida</span>
        </Button>
        <Button
          variant="ghost"
          size="sm"
          fullWidth
          onclick={handleLogout}
          disabled={authState.isBusy}
          class="justify-start px-2"
        >
          <LogOut size={13} />
          <span>Wyloguj</span>
        </Button>
      </div>
    </div>
  </Popover>
{/if}
