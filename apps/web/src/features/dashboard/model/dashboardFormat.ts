import type { TagSortMetric, TagStat } from "./dashboardTypes";

const kmFormatter1 = new Intl.NumberFormat("pl-PL", {
  minimumFractionDigits: 1,
  maximumFractionDigits: 1,
});

const kmFormatter0 = new Intl.NumberFormat("pl-PL", {
  maximumFractionDigits: 0,
});

const intFormatter = new Intl.NumberFormat("pl-PL", {
  maximumFractionDigits: 0,
});

export function formatKm(km: number, compact = false): string {
  const safe = Number.isFinite(km) ? Math.max(0, km) : 0;
  if (compact && safe >= 100) {
    return `${kmFormatter0.format(safe)} km`;
  }
  return `${kmFormatter1.format(safe)} km`;
}

export function formatMeters(meters: number): string {
  const safe = Number.isFinite(meters) ? Math.max(0, Math.round(meters)) : 0;
  return `${intFormatter.format(safe)} m`;
}

export function formatSignedAscent(meters: number): string {
  return `+${formatMeters(meters)}`;
}

export function formatSignedDescent(meters: number): string {
  return `-${formatMeters(meters)}`;
}

export function formatInteger(value: number): string {
  const safe = Number.isFinite(value) ? Math.round(value) : 0;
  return intFormatter.format(safe);
}

export function formatEffortDuration(totalMinutes: number): string {
  const rounded = Math.max(0, Math.round(totalMinutes));
  if (rounded === 0) return "0 h";
  const hours = Math.floor(rounded / 60);
  const mins = rounded % 60;
  if (hours === 0) return `${mins} min`;
  if (mins === 0 || hours >= 100) return `${intFormatter.format(hours)} h`;
  return `${intFormatter.format(hours)} h ${mins} min`;
}

export function formatTripsCount(n: number): string {
  const safe = Math.max(0, Math.round(n));
  const mod10 = safe % 10;
  const mod100 = safe % 100;
  if (safe === 1) return "1 wycieczka";
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return `${intFormatter.format(safe)} wycieczki`;
  }
  return `${intFormatter.format(safe)} wycieczek`;
}

export function formatPolishDate(isoDate: string | null): string | null {
  if (!isoDate) return null;
  const parts = isoDate.split("-");
  if (parts.length !== 3) return isoDate;
  const [y, m, d] = parts;
  return `${d}.${m}.${y}`;
}

export function sortTagsByMetric(
  tags: readonly TagStat[],
  metric: TagSortMetric,
): TagStat[] {
  return [...tags].sort((a, b) => {
    if (metric === "ascent") {
      return (
        b.ascent_m - a.ascent_m ||
        b.distance_km - a.distance_km ||
        a.tag.localeCompare(b.tag, "pl")
      );
    }
    if (metric === "trips") {
      return (
        b.trip_count - a.trip_count ||
        b.distance_km - a.distance_km ||
        a.tag.localeCompare(b.tag, "pl")
      );
    }
    return (
      b.distance_km - a.distance_km ||
      b.trip_count - a.trip_count ||
      a.tag.localeCompare(b.tag, "pl")
    );
  });
}
