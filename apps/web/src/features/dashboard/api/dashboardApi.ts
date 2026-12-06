import { apiJson } from "@/shared/api/apiClient";
import type {
  RouteRecord,
  RouteRecords,
  RouteStats,
  StatsScope,
  StatsTotals,
  TagStat,
  TimelineBucket,
  TimelineGranularity,
} from "../model/dashboardTypes";

interface StatsTotalsDto {
  trip_count: number;
  owned_count: number;
  shared_count: number;
  total_distance_km: number;
  avg_distance_km: number;
  total_ascent_m: number;
  avg_ascent_m: number | null;
  total_descent_m: number;
  total_got_points: number;
  total_estimated_minutes: number;
}

interface TimelineBucketDto {
  key: string;
  label: string;
  trip_count: number;
  distance_km: number;
  ascent_m: number;
}

interface RouteRecordDto {
  route_id: string;
  route_name: string;
  trip_date: string | null;
  value: number;
}

interface RouteRecordsDto {
  longest_distance: RouteRecordDto | null;
  biggest_ascent: RouteRecordDto | null;
  highest_elevation: RouteRecordDto | null;
  steepest_climb: RouteRecordDto | null;
}

interface TagStatDto {
  tag: string;
  trip_count: number;
  distance_km: number;
  ascent_m: number;
}

interface RouteStatsResponseDto {
  scope: string;
  year: number | null;
  has_shared_routes: boolean;
  available_years: number[];
  undated_count: number;
  totals: StatsTotalsDto;
  timeline_granularity: string;
  timeline: TimelineBucketDto[];
  records: RouteRecordsDto;
  tags: TagStatDto[];
}

function parseScope(raw: string): StatsScope {
  if (raw === "mine" || raw === "shared") return raw;
  return "all";
}

function parseGranularity(raw: string): TimelineGranularity {
  return raw === "month" ? "month" : "year";
}

function mapRecordFromDto(dto: RouteRecordDto | null): RouteRecord | null {
  if (!dto) return null;
  return {
    route_id: dto.route_id,
    route_name: dto.route_name,
    trip_date: dto.trip_date ?? null,
    value: dto.value ?? 0,
  };
}

function mapRecordsFromDto(dto: RouteRecordsDto): RouteRecords {
  return {
    longest_distance: mapRecordFromDto(dto.longest_distance),
    biggest_ascent: mapRecordFromDto(dto.biggest_ascent),
    highest_elevation: mapRecordFromDto(dto.highest_elevation),
    steepest_climb: mapRecordFromDto(dto.steepest_climb),
  };
}

function mapTotalsFromDto(dto: StatsTotalsDto): StatsTotals {
  return {
    trip_count: dto.trip_count ?? 0,
    owned_count: dto.owned_count ?? 0,
    shared_count: dto.shared_count ?? 0,
    total_distance_km: dto.total_distance_km ?? 0,
    avg_distance_km: dto.avg_distance_km ?? 0,
    total_ascent_m: dto.total_ascent_m ?? 0,
    avg_ascent_m: dto.avg_ascent_m ?? null,
    total_descent_m: dto.total_descent_m ?? 0,
    total_got_points: dto.total_got_points ?? 0,
    total_estimated_minutes: dto.total_estimated_minutes ?? 0,
  };
}

function mapRouteStatsFromDto(dto: RouteStatsResponseDto): RouteStats {
  const timeline: TimelineBucket[] = Array.isArray(dto.timeline)
    ? dto.timeline.map((b) => ({
        key: b.key,
        label: b.label,
        trip_count: b.trip_count ?? 0,
        distance_km: b.distance_km ?? 0,
        ascent_m: b.ascent_m ?? 0,
      }))
    : [];

  const tags: TagStat[] = Array.isArray(dto.tags)
    ? dto.tags.map((t) => ({
        tag: t.tag,
        trip_count: t.trip_count ?? 0,
        distance_km: t.distance_km ?? 0,
        ascent_m: t.ascent_m ?? 0,
      }))
    : [];

  return {
    scope: parseScope(dto.scope),
    year: dto.year ?? null,
    has_shared_routes: Boolean(dto.has_shared_routes),
    available_years: Array.isArray(dto.available_years)
      ? dto.available_years
      : [],
    undated_count: dto.undated_count ?? 0,
    totals: mapTotalsFromDto(dto.totals),
    timeline_granularity: parseGranularity(dto.timeline_granularity),
    timeline,
    records: mapRecordsFromDto(dto.records),
    tags,
  };
}

export async function fetchRouteStats(
  scope: StatsScope,
  year: number | null,
): Promise<RouteStats> {
  const params = new URLSearchParams();
  params.set("scope", scope);
  if (year !== null) {
    params.set("year", String(year));
  }
  const dto = await apiJson<RouteStatsResponseDto>(
    `/routes/stats?${params.toString()}`,
  );
  return mapRouteStatsFromDto(dto);
}
