import { apiFetch, apiJson, assertApiOk } from "@/shared/api/apiClient";
import {
  mapReleaseFromDto,
  type MobileReleaseDto,
} from "@/features/mobile-app/api/mobileReleasesApi";
import type {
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
