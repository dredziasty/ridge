import { apiFetch, apiJson, assertApiOk } from "@/shared/api/apiClient";
import {
  normalizePresetConfig,
  type CreatePresetPayload,
  type PresetConfig,
  type StudioPreset,
  type UpdatePresetPayload,
} from "../model/presetConfig";

interface StudioPresetDto {
  id: string;
  name: string;
  description?: string;
  is_default: boolean;
  is_system: boolean;
  can_edit: boolean;
  config?: Partial<PresetConfig> | null;
  created_at: string;
  updated_at: string;
}

function mapStudioPresetFromDto(dto: StudioPresetDto): StudioPreset {
  return {
    id: dto.id,
    name: dto.name,
    description: dto.description ?? "",
    is_default: Boolean(dto.is_default),
    is_system: Boolean(dto.is_system),
    can_edit: Boolean(dto.can_edit),
    config: normalizePresetConfig(dto.config),
    created_at: dto.created_at,
    updated_at: dto.updated_at,
  };
}

export async function listStudioPresets(): Promise<StudioPreset[]> {
  const dtos = await apiJson<StudioPresetDto[]>("/studio/presets");
  return dtos.map(mapStudioPresetFromDto);
}

export async function createStudioPreset(
  payload: CreatePresetPayload,
): Promise<StudioPreset> {
  const dto = await apiJson<StudioPresetDto>("/studio/presets", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      ...payload,
      config: normalizePresetConfig(payload.config),
    }),
  });
  return mapStudioPresetFromDto(dto);
}

export async function updateStudioPreset(
  id: string,
  payload: UpdatePresetPayload,
): Promise<StudioPreset> {
  const dto = await apiJson<StudioPresetDto>(`/studio/presets/${id}`, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      ...payload,
      ...(payload.config
        ? { config: normalizePresetConfig(payload.config) }
        : {}),
    }),
  });
  return mapStudioPresetFromDto(dto);
}

export async function deleteStudioPreset(id: string): Promise<void> {
  await assertApiOk(
    await apiFetch(`/studio/presets/${id}`, { method: "DELETE" }),
  );
}
