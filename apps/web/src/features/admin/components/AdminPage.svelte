<script lang="ts">
  import { onMount } from "svelte";
  import { ArrowLeft, Settings, ShieldAlert } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { adminState } from "../state/admin.svelte";
  import AdminCacheSection from "./AdminCacheSection.svelte";
  import AdminDatabaseSection from "./AdminDatabaseSection.svelte";
  import AdminProvidersSection from "./AdminProvidersSection.svelte";
  import AdminUsersSection from "./AdminUsersSection.svelte";

  onMount(() => {
    if (!authState.isAdmin) return;
    void adminState.loadCacheStats();
    void adminState.loadDbStats();
    void adminState.loadUsers();
  });
</script>

<div class="min-h-screen w-full bg-canvas text-ink">
  <header
    class="sticky top-0 z-10 flex h-13 items-center justify-between gap-3 border-b border-line bg-surface/90 px-4 backdrop-blur-md"
  >
    <div class="flex items-center gap-3">
      <Button size="sm" variant="ghost" onclick={() => navigateTo("/")}>
        <ArrowLeft size={15} />
        <span>Mapa</span>
      </Button>

      <div class="h-5 w-px bg-line-subtle"></div>

      <div
        class="flex h-7 w-7 items-center justify-center rounded-sm bg-accent-soft text-accent"
      >
        <Settings size={15} />
      </div>
      <h1 class="m-0 text-sm font-semibold text-ink">Ridge · Panel Admina</h1>
    </div>

    <UserMenu />
  </header>

  {#if !authState.isAdmin}
    <main
      class="mx-auto flex max-w-md flex-col items-center gap-4 px-5 py-20 text-center"
    >
      <div
        class="flex h-12 w-12 items-center justify-center rounded-md bg-danger-soft text-danger"
      >
        <ShieldAlert size={24} />
      </div>
      <h2 class="m-0 text-base font-semibold text-ink">
        Brak uprawnień administratora
      </h2>
      <p class="m-0 text-xs leading-relaxed text-ink-muted">
        Ten panel wymaga przynależności do grupy administratorów w serwerze SSO.
      </p>
      <Button variant="primary" onclick={() => navigateTo("/")}>
        <ArrowLeft size={14} />
        <span>Wróć na mapę</span>
      </Button>
    </main>
  {:else}
    <main
      class="mx-auto grid max-w-6xl grid-cols-1 items-start gap-5 p-5 lg:grid-cols-[2fr_1fr]"
    >
      <div class="flex flex-col gap-5">
        <AdminUsersSection />
        <AdminProvidersSection />
      </div>

      <div class="flex flex-col gap-5">
        <AdminCacheSection />
        <AdminDatabaseSection />
      </div>
    </main>
  {/if}
</div>
