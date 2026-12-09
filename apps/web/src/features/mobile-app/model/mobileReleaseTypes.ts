export type AndroidAbi = "arm64-v8a" | "armeabi-v7a" | "x86_64" | "universal";

const ANDROID_ABI_META: ReadonlyArray<{
  value: AndroidAbi;
  label: string;
  hint: string;
}> = [
  {
    value: "arm64-v8a",
    label: "arm64-v8a (zalecane)",
    hint: "Nowoczesne telefony Android 64-bit",
  },
  {
    value: "universal",
    label: "universal",
    hint: "Uniwersalny pakiet dla wszystkich architektur",
  },
  {
    value: "armeabi-v7a",
    label: "armeabi-v7a",
    hint: "Starsze urządzenia Android 32-bit",
  },
  {
    value: "x86_64",
    label: "x86_64",
    hint: "Emulatory i Chromebooki",
  },
];

export interface MobileReleaseArtifact {
  id: string;
  abi: AndroidAbi | string;
  file_name: string;
  size_bytes: number;
  sha256: string;
  mime_type: string;
  uploaded_at: string;
  download_url: string;
}

export interface MobileRelease {
  id: string;
  platform: string;
  version_name: string;
  version_code: number;
  changelog: string;
  published_at: string;
  artifacts: MobileReleaseArtifact[];
  recommended_artifact: MobileReleaseArtifact | null;
}

export interface ReleaseStorageStats {
  storage_dir: string;
  dir_exists: boolean;
  total_files: number;
  total_bytes: number;
  temp_files: number;
  temp_bytes: number;
}

export function abiLabel(abi: string): string {
  const found = ANDROID_ABI_META.find((opt) => opt.value === abi);
  return found ? found.label : abi;
}

export function abiHint(abi: string): string {
  const found = ANDROID_ABI_META.find((opt) => opt.value === abi);
  return found ? found.hint : "";
}

export function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  const kb = bytes / 1024;
  if (kb < 1024) return `${kb.toFixed(1)} KB`;
  const mb = kb / 1024;
  return `${mb.toFixed(1)} MB`;
}

export function formatReleaseDate(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return iso;
  return date.toLocaleDateString("pl-PL", {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
}
