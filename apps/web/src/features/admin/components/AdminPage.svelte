<script lang="ts">
  import { onMount } from "svelte";
  import { ArrowLeft, Settings, ShieldAlert } from "@lucide/svelte";
  import { navigateTo } from "@/shared/navigation";
  import { Button } from "@/shared/ui";
  import UserMenu from "@/features/auth/components/UserMenu.svelte";
  import { authState } from "@/features/auth/state/auth.svelte";
  import { mapState } from "@/features/map/state/map.svelte";
  import { formatBytes } from "../lib/formatters";
  import type { AdminSectionId } from "../model/photoStorageStats";
  import { adminState } from "../state/admin.svelte";
  import { adminMobileReleasesState } from "../state/adminMobileReleases.svelte";
  import AdminMobileReleasesSection from "./AdminMobileReleasesSection.svelte";
  import AdminProvidersSection from "./AdminProvidersSection.svelte";
  import AdminSidebar from "./AdminSidebar.svelte";
  import AdminStorageView from "./AdminStorageView.svelte";
  import AdminUsersSection from "./AdminUsersSection.svelte";

  function parseSectionHash(hash: string): AdminSectionId {
    const normalized = hash.replace(/^#/, "").trim().toLowerCase();
    if (
      normalized === "users" ||
      normalized === "providers" ||
      normalized === "mobile" ||
      normalized === "storage"
    ) {
      return normalized;
    }
    return "users";
  }

  let activeSection = $state<AdminSectionId>(
    typeof window !== "undefined" ? parseSectionHash(window.location.hash) : "users",
  );

  let totalDiskLabel = $derived.by(() => {
    const hasAny =
      adminState.photoStats !== null ||
      adminMobileReleasesState.storage !== null ||
      adminState.cacheStats !== null ||
      adminState.dbStats !== null;
    if (!hasAny) return null;
    const total =
      (adminState.photoStats?.total_bytes ?? 0) +
      (adminMobileReleasesState.storage?.total_bytes ?? 0) +
      (adminState.cacheStats?.disk_bytes ?? 0) +
      (adminState.dbStats?.total_bytes ?? 0);
    return formatBytes(total);
  });

  function selectSection(section: AdminSectionId) {
    activeSection = section;
    if (typeof window !== "undefined") {
      const nextHash = `#${section}`;
      if (window.location.hash !== nextHash) {
        window.history.replaceState(null, "", nextHash);
      }
    }
  }

  onMount(() => {
    const handleHashChange = () => {
      activeSection = parseSectionHash(window.location.hash);
    };
    window.addEventListener("hashchange", handleHashChange);

    if (!authState.isAdmin) {
      return () => {
        window.removeEventListener("hashchange", handleHashChange);
      };
    }

    void adminState.loadCacheStats();
    void adminState.loadDbStats();
    void adminState.loadPhotoStats();
    void adminState.loadUsers();
    void adminMobileReleasesState.load();
    const unsubscribeAdminLive = adminState.subscribeAdminLive();
    const unsubscribeReleasesLive = adminMobileReleasesState.subscribeLive();

    return () => {
      window.removeEventListener("hashchange", handleHashChange);
      unsubscribeAdminLive();
      unsubscribeReleasesLive();
    };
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
      <h1 class="m-0 text-sm font-semibold text-ink">
        Ridge · Panel administratora
      </h1>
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
        Wymagana rola administratora.
      </p>
      <Button variant="primary" onclick={() => navigateTo("/")}>
        <ArrowLeft size={14} />
        <span>Wróć na mapę</span>
      </Button>
    </main>
  {:else}
    <main
      class="mx-auto flex max-w-6xl flex-col gap-5 p-5 lg:flex-row lg:items-start"
    >
      <AdminSidebar
        {activeSection}
        onSelect={selectSection}
        usersCount={adminState.users.length}
        providersCount={mapState.mapConfig?.basemaps.length ?? 0}
        latestMobileVersion={adminMobileReleasesState.latestVersionLabel}
        {totalDiskLabel}
      />

      <div class="min-w-0 flex-1">
        {#if activeSection === "users"}
          <AdminUsersSection />
        {:else if activeSection === "providers"}
          <AdminProvidersSection />
        {:else if activeSection === "mobile"}
          <AdminMobileReleasesSection />
        {:else}
          <AdminStorageView />
        {/if}
      </div>
    </main>
  {/if}
</div>
