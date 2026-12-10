import { API_URL, apiFetch, apiJson } from "@/shared/api/apiClient";

export type UserRole = "admin" | "user";

export interface UserMapLayersSettings {
  trails_vector: boolean;
  trails_hiking: boolean;
  hillshade: boolean;
  route: boolean;
  photos?: boolean;
  show_all_routes: boolean;
}

export interface UserMapSettings {
  basemap: string | null;
  is_3d: boolean;
  exaggeration: number;
  layers: UserMapLayersSettings;
  planning_route_color?: string;
  display_route_color?: string;
}

export interface UserProfile {
  id: string;
  username: string;
  display_name: string;
  role: UserRole;
  map_settings?: UserMapSettings;
}

export interface AuthStatusResponse {
  authenticated: boolean;
  user: UserProfile | null;
}

export interface LogoutResponse {
  ok: boolean;
  end_session_url?: string | null;
}

export interface PeerUser {
  id: string;
  username: string;
  display_name: string;
}

interface UserProfileDto {
  id: string;
  username: string;
  display_name: string;
  role: string;
  map_settings?: UserMapSettings;
}

interface AuthStatusDto {
  authenticated: boolean;
  user?: UserProfileDto | null;
}

interface LogoutDto {
  ok: boolean;
  end_session_url?: string | null;
}

interface PeerUserDto {
  id: string;
  username: string;
  display_name: string;
}

function mapUserProfileFromDto(dto: UserProfileDto): UserProfile {
  return {
    id: dto.id,
    username: dto.username,
    display_name: dto.display_name,
    role: dto.role === "admin" ? "admin" : "user",
    map_settings: dto.map_settings,
  };
}

function mapAuthStatusFromDto(dto: AuthStatusDto): AuthStatusResponse {
  return {
    authenticated: Boolean(dto.authenticated),
    user: dto.user ? mapUserProfileFromDto(dto.user) : null,
  };
}

function mapLogoutFromDto(dto: LogoutDto): LogoutResponse {
  return {
    ok: Boolean(dto.ok),
    end_session_url: dto.end_session_url ?? null,
  };
}

function mapPeerUserFromDto(dto: PeerUserDto): PeerUser {
  return {
    id: dto.id,
    username: dto.username,
    display_name: dto.display_name,
  };
}

export async function fetchAuthStatus(): Promise<AuthStatusResponse> {
  const dto = await apiJson<AuthStatusDto>("/auth/status");
  return mapAuthStatusFromDto(dto);
}

export function buildSsoLoginUrl(nextPath?: string): string {
  const safeNext =
    nextPath && nextPath.startsWith("/") && !nextPath.startsWith("//")
      ? nextPath
      : "/";
  const params = new URLSearchParams({ next: safeNext });
  return `${API_URL}/auth/login?${params.toString()}`;
}

export async function postLogout(): Promise<LogoutResponse> {
  const dto = await apiJson<LogoutDto>("/auth/logout", { method: "POST" });
  return mapLogoutFromDto(dto);
}

export async function listPeerUsers(): Promise<PeerUser[]> {
  const dtos = await apiJson<PeerUserDto[]>("/users");
  return dtos.map(mapPeerUserFromDto);
}

export async function saveUserMapSettings(
  settings: UserMapSettings,
  signal?: AbortSignal,
): Promise<void> {
  try {
    await apiFetch("/auth/me/map-settings", {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(settings),
      signal,
    });
  } catch {
    // Silent failure by design: never interrupt frontend work if persistence fails.
  }
}
