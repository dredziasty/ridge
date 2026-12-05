import {
  buildCumulativeDistancesM,
  haversineDistanceM,
  sampleElevationAtDistance,
  type ElevationSample,
} from "./elevation";

export interface ParsedGpx {
  name: string;
  coords: [number, number][];
  distanceKm: number;
  elevationProfile: ElevationSample[] | null;
  timestamps: (number | null)[] | null;
  tripDate: string | null;
}

export function parseGpx(xmlText: string, fallbackName = "Import GPX"): ParsedGpx {
  const doc = new DOMParser().parseFromString(xmlText, "application/xml");
  if (doc.querySelector("parsererror")) {
    throw new Error("Nieprawidłowy plik GPX (błąd XML)");
  }

  const name =
    doc.querySelector("trk > name, rte > name, metadata > name")?.textContent?.trim() ||
    fallbackName.replace(/\.gpx$/i, "");

  let points = Array.from(doc.querySelectorAll("trkpt"));
  if (points.length < 2) {
    points = Array.from(doc.querySelectorAll("rtept"));
  }
  if (points.length < 2) {
    throw new Error("Plik GPX nie zawiera punktów trasy");
  }

  const coords: [number, number][] = [];
  const profile: ElevationSample[] = [];
  const timestamps: (number | null)[] = [];
  let hasAnyTimestamp = false;
  let firstTimestampSec: number | null = null;
  let distanceM = 0;

  for (const point of points) {
    const latText = point.getAttribute("lat");
    const lonText = point.getAttribute("lon");
    if (latText === null || lonText === null) continue;

    const lat = Number(latText);
    const lon = Number(lonText);
    if (!Number.isFinite(lat) || !Number.isFinite(lon)) continue;

    const coord: [number, number] = [lon, lat];
    const previous = coords.at(-1);
    if (previous) distanceM += haversineDistanceM(previous, coord);
    coords.push(coord);

    const elevationText = point.querySelector("ele")?.textContent?.trim();
    const elevationM = elevationText ? Number(elevationText) : Number.NaN;
    if (Number.isFinite(elevationM)) {
      profile.push({ distance_m: distanceM, elevation_m: elevationM });
    }

    const timeText = point.querySelector("time")?.textContent?.trim();
    const parsedMs = timeText ? Date.parse(timeText) : Number.NaN;
    if (Number.isFinite(parsedMs)) {
      const sec = Math.floor(parsedMs / 1000);
      timestamps.push(sec);
      hasAnyTimestamp = true;
      if (firstTimestampSec === null) firstTimestampSec = sec;
    } else {
      timestamps.push(null);
    }
  }

  if (coords.length < 2) {
    throw new Error("Za mało poprawnych współrzędnych w pliku GPX");
  }

  const tripDate =
    firstTimestampSec !== null
      ? new Date(firstTimestampSec * 1000).toISOString().slice(0, 10)
      : null;

  return {
    name,
    coords,
    distanceKm: distanceM / 1000,
    elevationProfile: profile.length === coords.length ? profile : null,
    timestamps: hasAnyTimestamp ? timestamps : null,
    tripDate,
  };
}

function escapeXml(text: string): string {
  return text
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

export function sanitizeGpxFilename(name: string): string {
  const map: Record<string, string> = {
    ą: "a",
    ć: "c",
    ę: "e",
    ł: "l",
    ń: "n",
    ó: "o",
    ś: "s",
    ź: "z",
    ż: "z",
  };
  const normalized = name
    .trim()
    .toLowerCase()
    .replace(/[ąćęłńóśźż]/g, (ch) => map[ch] ?? ch)
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 64);
  return `${normalized || "ridge-trasa"}.gpx`;
}

export function serializeGpx(
  name: string,
  coords: [number, number][],
  elevationProfile: ElevationSample[] | null,
  trackTimestamps?: (number | null)[] | null,
): string {
  const safeName = escapeXml(name.trim() || "Trasa Ridge");
  const isoTime = new Date().toISOString();

  const hasElev = Boolean(elevationProfile && elevationProfile.length >= 2);
  const hasTimestamps = Boolean(
    trackTimestamps && trackTimestamps.length === coords.length,
  );
  const cumDistances = hasElev ? buildCumulativeDistancesM(coords) : [];
  const totalCoordsM = cumDistances.at(-1) ?? 0;
  const totalProfileM = elevationProfile?.at(-1)?.distance_m ?? 0;

  const lines: string[] = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<gpx version="1.1" creator="Ridge" xmlns="http://www.topografix.com/GPX/1/1">',
    "  <metadata>",
    `    <name>${safeName}</name>`,
    `    <time>${isoTime}</time>`,
    "  </metadata>",
    "  <trk>",
    `    <name>${safeName}</name>`,
    "    <trkseg>",
  ];

  for (let i = 0; i < coords.length; i++) {
    const [lon, lat] = coords[i];
    const children: string[] = [];
    if (hasElev && elevationProfile && totalCoordsM > 0 && totalProfileM > 0) {
      const mappedDist = (cumDistances[i] / totalCoordsM) * totalProfileM;
      const ele = sampleElevationAtDistance(elevationProfile, mappedDist);
      children.push(`<ele>${ele.toFixed(1)}</ele>`);
    }
    const ts = hasTimestamps ? trackTimestamps?.[i] : null;
    if (typeof ts === "number" && Number.isFinite(ts)) {
      children.push(`<time>${new Date(ts * 1000).toISOString()}</time>`);
    }
    if (children.length > 0) {
      lines.push(
        `      <trkpt lat="${lat.toFixed(6)}" lon="${lon.toFixed(6)}">${children.join("")}</trkpt>`,
      );
    } else {
      lines.push(
        `      <trkpt lat="${lat.toFixed(6)}" lon="${lon.toFixed(6)}" />`,
      );
    }
  }

  lines.push("    </trkseg>", "  </trk>", "</gpx>", "");
  return lines.join("\n");
}
