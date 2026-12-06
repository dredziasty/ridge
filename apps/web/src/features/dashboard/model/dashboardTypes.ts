export type StatsScope = "all" | "mine" | "shared";
export type TimelineGranularity = "month" | "year";
export type TimelineMetric = "distance" | "ascent" | "trips";
export type TagSortMetric = "distance" | "ascent" | "trips";

export interface StatsTotals {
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

export interface TimelineBucket {
  key: string;
  label: string;
  trip_count: number;
  distance_km: number;
  ascent_m: number;
}

export interface RouteRecord {
  route_id: string;
  route_name: string;
  trip_date: string | null;
  value: number;
}

export interface RouteRecords {
  longest_distance: RouteRecord | null;
  biggest_ascent: RouteRecord | null;
  highest_elevation: RouteRecord | null;
  steepest_climb: RouteRecord | null;
}

export interface TagStat {
  tag: string;
  trip_count: number;
  distance_km: number;
  ascent_m: number;
}

export interface RouteStats {
  scope: StatsScope;
  year: number | null;
  has_shared_routes: boolean;
  available_years: number[];
  undated_count: number;
  totals: StatsTotals;
  timeline_granularity: TimelineGranularity;
  timeline: TimelineBucket[];
  records: RouteRecords;
  tags: TagStat[];
}
