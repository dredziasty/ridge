<script lang="ts">
  import { HardDrive, RefreshCw } from "@lucide/svelte";
  import { Badge, Button, StatTile } from "@/shared/ui";
  import { formatBytes } from "../lib/formatters";
  import { adminState } from "../state/admin.svelte";
</script>

<section
  class="flex flex-col gap-4 rounded-lg border border-line bg-surface p-5"
>
  <div class="flex items-center justify-between gap-2">
    <div class="flex items-center gap-2">
      <HardDrive size={17} class="text-accent" />
      <h2 class="m-0 text-base font-semibold text-ink">
        Baza danych PostgreSQL
      </h2>
    </div>
    {#if adminState.dbStats}
      <Badge tone="neutral">{adminState.dbStats.database_name}</Badge>
    {/if}
  </div>

  <p class="m-0 text-xs leading-relaxed text-ink-muted">
    Rozmiar bazy na dysku oraz rozbicie tabel aplikacji (PostGIS + indeksy).
  </p>

  {#if adminState.dbStats}
    <div class="grid grid-cols-2 gap-2.5">
      <StatTile
        label="Rozmiar bazy"
        value={formatBytes(adminState.dbStats.total_bytes)}
      />
      <StatTile
        label="Dane tabel"
        value={formatBytes(adminState.dbStats.tables_bytes)}
      />
      <StatTile
        label="Indeksy"
        value={formatBytes(adminState.dbStats.indexes_bytes)}
      />
      <StatTile
        label="Rekordy"
        value={adminState.dbStats.total_rows_estimate.toLocaleString("pl-PL")}
      />
    </div>

    {#if adminState.dbStats.tables.length > 0}
      <div class="flex flex-col gap-2 border-t border-line-subtle pt-3">
        <span
          class="text-[11px] font-medium uppercase tracking-wider text-ink-muted"
        >
          Tabele aplikacji
        </span>
        <ul class="m-0 flex list-none flex-col gap-2 p-0">
          {#each adminState.dbStats.tables as table (table.name)}
            {@const share =
              adminState.dbStats.total_bytes > 0
                ? Math.min(
                    100,
                    (table.total_bytes / adminState.dbStats.total_bytes) * 100,
                  )
                : 0}
            <li class="flex flex-col gap-1">
              <div class="flex items-baseline justify-between gap-2 text-xs">
                <code class="truncate font-mono text-[11px] text-ink">
                  {table.name}
                </code>
                <div
                  class="flex shrink-0 items-baseline gap-2 font-mono text-[11px] tabular-nums"
                >
                  <span class="text-ink-muted">
                    {table.row_estimate.toLocaleString("pl-PL")}
                  </span>
                  <span class="font-medium text-ink">
                    {formatBytes(table.total_bytes)}
                  </span>
                </div>
              </div>
              <div class="h-1 w-full overflow-hidden rounded-full bg-elevated">
                <div
                  class="h-full rounded-full bg-accent/80 transition-all"
                  style={`width: ${Math.max(share, table.total_bytes > 0 ? 1.5 : 0)}%`}
                ></div>
              </div>
            </li>
          {/each}
        </ul>
      </div>
    {/if}
  {:else if adminState.dbStatsError}
    <p
      class="m-0 rounded-sm border border-danger/30 bg-danger-soft px-3 py-2 text-xs text-danger"
    >
      Nie udało się pobrać statystyk: {adminState.dbStatsError}
    </p>
  {:else}
    <p class="m-0 text-xs text-ink-muted">Ładowanie statystyk...</p>
  {/if}

  <div class="pt-1">
    <Button
      variant="secondary"
      fullWidth
      onclick={() => void adminState.loadDbStats()}
      disabled={adminState.dbStatsLoading}
    >
      <RefreshCw
        size={14}
        class={adminState.dbStatsLoading ? "animate-spin" : ""}
      />
      <span>{adminState.dbStatsLoading ? "Odświeżanie..." : "Odśwież"}</span>
    </Button>
  </div>
</section>
