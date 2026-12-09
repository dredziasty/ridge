import { API_URL, apiJson } from "@/shared/api/apiClient";
import type {
  MobileRelease,
  MobileReleaseArtifact,
} from "../model/mobileReleaseTypes";

export interface MobileReleaseArtifactDto {
  id: string;
  abi: string;
  file_name: string;
  size_bytes: number;
  sha256: string;
  mime_type: string;
  uploaded_at: string;
  download_url: string;
}

export interface MobileReleaseDto {
  id: string;
  platform: string;
  version_name: string;
  version_code: number;
  changelog: string;
  published_at: string;
  published_by_name?: string | null;
  artifacts: MobileReleaseArtifactDto[];
  recommended_artifact?: MobileReleaseArtifactDto | null;
}

interface LatestMobileReleaseResponseDto {
  latest: MobileReleaseDto | null;
}

export function mapArtifactFromDto(
  dto: MobileReleaseArtifactDto,
): MobileReleaseArtifact {
  return {
    id: dto.id,
    abi: dto.abi,
    file_name: dto.file_name,
    size_bytes: dto.size_bytes,
    sha256: dto.sha256,
    mime_type: dto.mime_type,
    uploaded_at: dto.uploaded_at,
    download_url: dto.download_url,
  };
}

export function mapReleaseFromDto(dto: MobileReleaseDto): MobileRelease {
  return {
    id: dto.id,
    platform: dto.platform,
    version_name: dto.version_name,
    version_code: dto.version_code,
    changelog: dto.changelog,
    published_at: dto.published_at,
    published_by_name: dto.published_by_name ?? null,
    artifacts: dto.artifacts.map(mapArtifactFromDto),
    recommended_artifact: dto.recommended_artifact
      ? mapArtifactFromDto(dto.recommended_artifact)
      : null,
  };
}

export function buildArtifactDownloadUrl(
  releaseId: string,
  artifactId: string,
): string {
  const base = API_URL.replace(/\/+$/, "");
  return `${base}/mobile/releases/${encodeURIComponent(releaseId)}/artifacts/${encodeURIComponent(artifactId)}/download`;
}

export async function fetchLatestMobileRelease(): Promise<MobileRelease | null> {
  const dto = await apiJson<LatestMobileReleaseResponseDto>(
    "/mobile/releases/latest?platform=android",
  );
  return dto.latest ? mapReleaseFromDto(dto.latest) : null;
}

export async function fetchMobileReleases(limit = 10): Promise<MobileRelease[]> {
  const dtos = await apiJson<MobileReleaseDto[]>(
    `/mobile/releases?platform=android&limit=${encodeURIComponent(String(limit))}`,
  );
  return dtos.map(mapReleaseFromDto);
}
