import {
  API_URL,
  ApiError,
  CLIENT_ID,
  apiFetch,
  apiJson,
  assertApiOk,
} from "@/shared/api/apiClient";
import {
  mapReleaseFromDto,
  type MobileReleaseDto,
} from "@/features/mobile-app/api/mobileReleasesApi";
import type {
  AndroidAbi,
  MobileRelease,
  ReleaseStorageStats,
} from "@/features/mobile-app/model/mobileReleaseTypes";

interface ReleaseStorageStatsDto {
  storage_dir: string;
  dir_exists: boolean;
  total_files: number;
  total_bytes: number;
  temp_files: number;
  temp_bytes: number;
}

interface AdminMobileReleasesResponseDto {
  releases: MobileReleaseDto[];
  storage: ReleaseStorageStatsDto;
  max_upload_mb: number;
}

export interface AdminMobileReleasesPayload {
  releases: MobileRelease[];
  storage: ReleaseStorageStats;
  maxUploadMb: number;
}

export interface PublishMobileReleaseInput {
  file: File;
  versionName: string;
  versionCode: number;
  abi: AndroidAbi;
  changelog: string;
}

export interface AttachMobileArtifactInput {
  file: File;
  abi: AndroidAbi;
}

function mapStorageStatsFromDto(dto: ReleaseStorageStatsDto): ReleaseStorageStats {
  return {
    storage_dir: dto.storage_dir,
    dir_exists: Boolean(dto.dir_exists),
    total_files: dto.total_files,
    total_bytes: dto.total_bytes,
    temp_files: dto.temp_files,
    temp_bytes: dto.temp_bytes,
  };
}

export async function fetchAdminMobileReleases(): Promise<AdminMobileReleasesPayload> {
  const dto = await apiJson<AdminMobileReleasesResponseDto>(
    "/admin/mobile/releases",
  );
  return {
    releases: dto.releases.map(mapReleaseFromDto),
    storage: mapStorageStatsFromDto(dto.storage),
    maxUploadMb: dto.max_upload_mb,
  };
}

export function uploadMobileRelease(
  input: PublishMobileReleaseInput,
  onProgress?: (fraction: number) => void,
): Promise<MobileRelease> {
  const form = new FormData();
  form.append("platform", "android");
  form.append("version_name", input.versionName.trim());
  form.append("version_code", String(input.versionCode));
  form.append("abi", input.abi);
  form.append("changelog", input.changelog);
  form.append("file", input.file, input.file.name);
  return sendMultipartWithProgress("/admin/mobile/releases", form, onProgress);
}

export function attachMobileArtifact(
  releaseId: string,
  input: AttachMobileArtifactInput,
  onProgress?: (fraction: number) => void,
): Promise<MobileRelease> {
  const form = new FormData();
  form.append("abi", input.abi);
  form.append("file", input.file, input.file.name);
  return sendMultipartWithProgress(
    `/admin/mobile/releases/${encodeURIComponent(releaseId)}/artifacts`,
    form,
    onProgress,
  );
}

export async function updateMobileReleaseChangelog(
  releaseId: string,
  changelog: string,
): Promise<MobileRelease> {
  const dto = await apiJson<MobileReleaseDto>(
    `/admin/mobile/releases/${encodeURIComponent(releaseId)}`,
    {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ changelog }),
    },
  );
  return mapReleaseFromDto(dto);
}

export async function deleteMobileRelease(releaseId: string): Promise<void> {
  await assertApiOk(
    await apiFetch(`/admin/mobile/releases/${encodeURIComponent(releaseId)}`, {
      method: "DELETE",
    }),
  );
}

export async function deleteMobileArtifact(
  releaseId: string,
  artifactId: string,
): Promise<void> {
  await assertApiOk(
    await apiFetch(
      `/admin/mobile/releases/${encodeURIComponent(releaseId)}/artifacts/${encodeURIComponent(artifactId)}`,
      { method: "DELETE" },
    ),
  );
}

function sendMultipartWithProgress(
  path: string,
  form: FormData,
  onProgress?: (fraction: number) => void,
): Promise<MobileRelease> {
  const base = API_URL.replace(/\/+$/, "");
  const url = `${base}${path}`;

  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", url, true);
    xhr.withCredentials = true;
    xhr.setRequestHeader("X-Requested-With", "ridge");
    xhr.setRequestHeader("X-Ridge-Client-Id", CLIENT_ID);
    xhr.setRequestHeader("Accept", "application/json");

    xhr.upload.onprogress = (event) => {
      if (event.lengthComputable && event.total > 0) {
        onProgress?.(Math.min(1, event.loaded / event.total));
      }
    };

    xhr.onerror = () => {
      reject(new ApiError(0, "Błąd sieci podczas przesyłania pliku APK.", null));
    };

    xhr.onabort = () => {
      reject(new ApiError(0, "Przesyłanie pliku zostało anulowane.", null));
    };

    xhr.onload = () => {
      const text = xhr.responseText?.trim() ?? "";
      if (xhr.status >= 200 && xhr.status < 300) {
        try {
          const dto = JSON.parse(text) as MobileReleaseDto;
          onProgress?.(1);
          resolve(mapReleaseFromDto(dto));
        } catch {
          reject(
            new ApiError(xhr.status, "Nieprawidłowa odpowiedź serwera.", null),
          );
        }
        return;
      }

      let message = `HTTP ${xhr.status}`;
      let code: string | null = null;
      if (text) {
        try {
          const parsed = JSON.parse(text) as {
            message?: string;
            error?: string;
            code?: string;
          };
          message = parsed.message ?? parsed.error ?? text;
          code = typeof parsed.code === "string" ? parsed.code : null;
        } catch {
          message = text;
        }
      }
      reject(new ApiError(xhr.status, message, code));
    };

    xhr.send(form);
  });
}
