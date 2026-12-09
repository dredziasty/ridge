<script lang="ts">
  import { FileUp, Upload } from "@lucide/svelte";
  import { Button, InputField, Modal } from "@/shared/ui";
  import {
    ANDROID_ABI_OPTIONS,
    formatFileSize,
    parseApkFilenameHint,
    type AndroidAbi,
    type MobileRelease,
  } from "@/features/mobile-app/model/mobileReleaseTypes";
  import { adminMobileReleasesState } from "../state/adminMobileReleases.svelte";

  interface Props {
    open: boolean;
    attachTarget?: MobileRelease | null;
    onClose: () => void;
  }

  let { open = $bindable(false), attachTarget = null, onClose }: Props = $props();

  let selectedFile = $state<File | null>(null);
  let versionName = $state("");
  let versionCode = $state("");
  let abi = $state<AndroidAbi>("arm64-v8a");
  let changelog = $state("");
  let formError = $state<string | null>(null);
  let fileInputEl = $state<HTMLInputElement | undefined>(undefined);

  const isAttachMode = $derived(attachTarget !== null);
  const existingAbis = $derived(
    new Set(attachTarget?.artifacts.map((a) => a.abi) ?? []),
  );
  const maxBytes = $derived(adminMobileReleasesState.maxUploadMb * 1024 * 1024);

  $effect(() => {
    if (open) {
      selectedFile = null;
      formError = null;
      if (attachTarget) {
        versionName = attachTarget.version_name;
        versionCode = String(attachTarget.version_code);
        changelog = attachTarget.changelog;
        const firstFree = ANDROID_ABI_OPTIONS.find(
          (opt) => !existingAbis.has(opt.value),
        );
        abi = firstFree?.value ?? "universal";
      } else {
        const latest = adminMobileReleasesState.releases[0];
        versionName = "";
        versionCode = latest ? String(latest.version_code + 1) : "1";
        abi = "arm64-v8a";
        changelog = "";
      }
    }
  });

  function handleFileSelected(file: File | null) {
    formError = null;
    if (!file) {
      selectedFile = null;
      return;
    }
    if (!file.name.toLowerCase().endsWith(".apk")) {
      formError = "Wybierz plik instalacyjny Android (.apk).";
      return;
    }
    if (file.size > maxBytes) {
      formError = `Plik przekracza maksymalny limit ${adminMobileReleasesState.maxUploadMb} MB.`;
      return;
    }
    selectedFile = file;
    const hint = parseApkFilenameHint(file.name);
    if (!isAttachMode) {
      if (hint.versionName && !versionName.trim()) {
        versionName = hint.versionName;
      }
      if (hint.versionCode && (!versionCode.trim() || versionCode === "1")) {
        versionCode = String(hint.versionCode);
      }
    }
    if (hint.abi && !existingAbis.has(hint.abi)) {
      abi = hint.abi;
    }
  }

  function handleDrop(e: DragEvent) {
    e.preventDefault();
    const file = e.dataTransfer?.files?.[0] ?? null;
    handleFileSelected(file);
  }

  async function handleSubmit() {
    formError = null;
    if (!selectedFile) {
      formError = "Wybierz podpisany plik .apk do przesłania.";
      return;
    }

    try {
      if (attachTarget) {
        await adminMobileReleasesState.attachArtifact(attachTarget.id, {
          file: selectedFile,
          abi,
        });
      } else {
        const parsedCode = Number.parseInt(versionCode.trim(), 10);
        if (!versionName.trim()) {
          formError = "Podaj numer wersji (np. 1.0.0).";
          return;
        }
        if (!Number.isInteger(parsedCode) || parsedCode <= 0) {
          formError = "Numer kompilacji (versionCode) musi być dodatnią liczbą całkowitą.";
          return;
        }
        await adminMobileReleasesState.publishRelease({
          file: selectedFile,
          versionName: versionName.trim(),
          versionCode: parsedCode,
          abi,
          changelog,
        });
      }
      open = false;
      onClose();
    } catch (err) {
      formError =
        err instanceof Error ? err.message : "Nie udało się opublikować pliku APK.";
    }
  }

  const progressPct = $derived(
    Math.round(adminMobileReleasesState.uploadProgress * 100),
  );
</script>

<Modal
  bind:open
  title={attachTarget
    ? `Dodaj plik ABI do v${attachTarget.version_name}`
    : "Opublikuj nowe wydanie Android"}
  size="md"
  dismissible={!adminMobileReleasesState.uploading}
  {onClose}
>
  <div class="flex flex-col gap-3.5">
    <div
      role="region"
      aria-label="Strefa wyboru pliku APK"
      ondragover={(e) => e.preventDefault()}
      ondrop={handleDrop}
      class="flex flex-col items-center gap-2 rounded-md border border-dashed border-line bg-elevated/50 px-4 py-5 text-center"
    >
      <input
        bind:this={fileInputEl}
        type="file"
        accept=".apk,application/vnd.android.package-archive"
        class="hidden"
        onchange={(e) => handleFileSelected(e.currentTarget.files?.[0] ?? null)}
      />
      <FileUp size={20} class="text-accent" />
      {#if selectedFile}
        <div class="flex flex-col gap-0.5">
          <span class="font-mono text-xs font-medium text-ink">{selectedFile.name}</span>
          <span class="font-mono text-[11px] text-ink-muted tabular-nums">
            {formatFileSize(selectedFile.size)}
          </span>
        </div>
      {:else}
        <p class="m-0 text-xs text-ink-secondary">
          Upuść podpisany plik <code class="font-mono text-ink">.apk</code> lub wybierz z dysku
        </p>
        <span class="text-[11px] text-ink-muted">
          Limit serwera: {adminMobileReleasesState.maxUploadMb} MB
        </span>
      {/if}
      <Button
        size="sm"
        variant="secondary"
        disabled={adminMobileReleasesState.uploading}
        onclick={() => fileInputEl?.click()}
      >
        <span>{selectedFile ? "Zmień plik" : "Wybierz plik APK"}</span>
      </Button>
    </div>

    {#if !isAttachMode}
      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <InputField
          label="Wersja (versionName)"
          bind:value={versionName}
          placeholder="1.0.0"
          disabled={adminMobileReleasesState.uploading}
        />
        <InputField
          label="Build (versionCode)"
          type="number"
          bind:value={versionCode}
          placeholder="1"
          disabled={adminMobileReleasesState.uploading}
        />
      </div>
    {/if}

    <label class="flex flex-col gap-1.5">
      <span class="text-xs font-medium text-ink-secondary">Architektura (ABI)</span>
      <select
        bind:value={abi}
        disabled={adminMobileReleasesState.uploading}
        class="h-9 w-full rounded-sm border border-line bg-elevated px-2.5 text-[13px] text-ink outline-none focus:border-accent"
      >
        {#each ANDROID_ABI_OPTIONS as option (option.value)}
          <option value={option.value} disabled={existingAbis.has(option.value)}>
            {option.label}
            {existingAbis.has(option.value) ? " (już dodane)" : ""}
          </option>
        {/each}
      </select>
    </label>

    {#if !isAttachMode}
      <label class="flex flex-col gap-1.5">
        <span class="text-xs font-medium text-ink-secondary">Lista zmian (changelog)</span>
        <textarea
          bind:value={changelog}
          rows="4"
          disabled={adminMobileReleasesState.uploading}
          placeholder="- Poprawki stabilności mapy&#10;- Nowe funkcje offline"
          class="w-full resize-y rounded-sm border border-line bg-elevated px-2.5 py-2 text-[13px] text-ink outline-none focus:border-accent"
        ></textarea>
      </label>
    {/if}

    {#if adminMobileReleasesState.uploading}
      <div class="flex flex-col gap-1.5 rounded-md border border-line-subtle bg-elevated/60 p-3">
        <div class="flex items-center justify-between text-xs">
          <span class="text-ink-secondary">
            {progressPct < 100 ? "Przesyłanie pliku APK…" : "Weryfikowanie podpisu i SHA-256…"}
          </span>
          <span class="font-mono text-ink tabular-nums">{progressPct}%</span>
        </div>
        <div class="h-1.5 w-full overflow-hidden rounded-full bg-canvas">
          <div
            class="h-full bg-accent transition-all"
            style={`width: ${Math.max(progressPct, 3)}%`}
          ></div>
        </div>
      </div>
    {/if}

    {#if formError}
      <div
        role="alert"
        class="rounded-md border border-danger/35 bg-danger-soft px-3 py-2 text-xs text-danger"
      >
        {formError}
      </div>
    {/if}
  </div>

  {#snippet footer()}
    <Button
      variant="ghost"
      size="sm"
      disabled={adminMobileReleasesState.uploading}
      onclick={() => {
        open = false;
        onClose();
      }}
    >
      Anuluj
    </Button>
    <Button
      variant="primary"
      size="sm"
      disabled={adminMobileReleasesState.uploading || !selectedFile}
      onclick={() => void handleSubmit()}
    >
      <Upload size={14} />
      <span>{isAttachMode ? "Dodaj plik ABI" : "Opublikuj"}</span>
    </Button>
  {/snippet}
</Modal>
