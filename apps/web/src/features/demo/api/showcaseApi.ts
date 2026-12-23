import { decodeDemBuffer } from "@/features/studio/api/demDecoder";
import type {
  RouteDemData,
  RoutePlacesResponse,
} from "@/features/studio/model/studioTypes";
import type {
  ShowcaseManifest,
  ShowcaseRouteDetail,
} from "../model/demoTypes";

const SHOWCASE_BASE_PATH = "/demo";

async function fetchStaticJson<T>(
  path: string,
  signal?: AbortSignal,
): Promise<T> {
  const res = await fetch(path, {
    method: "GET",
    headers: { Accept: "application/json" },
    signal,
  });
  if (!res.ok) {
    throw new Error(`Nie udało się wczytać zasobu demo (${res.status})`);
  }
  return (await res.json()) as T;
}

export async function fetchShowcaseManifest(
  signal?: AbortSignal,
): Promise<ShowcaseManifest> {
  return fetchStaticJson<ShowcaseManifest>(
    `${SHOWCASE_BASE_PATH}/manifest.json`,
    signal,
  );
}

export async function fetchShowcaseRouteDetail(
  slug: string,
  signal?: AbortSignal,
): Promise<ShowcaseRouteDetail> {
  const safeSlug = encodeURIComponent(slug);
  return fetchStaticJson<ShowcaseRouteDetail>(
    `${SHOWCASE_BASE_PATH}/${safeSlug}/route.json`,
    signal,
  );
}

export async function fetchShowcaseDemBinary(
  slug: string,
  demSourceHint: string | null = "terrarium",
  signal?: AbortSignal,
): Promise<RouteDemData> {
  const safeSlug = encodeURIComponent(slug);
  const res = await fetch(`${SHOWCASE_BASE_PATH}/${safeSlug}/dem.bin`, {
    method: "GET",
    signal,
  });
  if (!res.ok) {
    throw new Error(`Nie udało się wczytać terenu demo (${res.status})`);
  }
  const buffer = await res.arrayBuffer();
  return decodeDemBuffer(buffer, demSourceHint);
}

export async function fetchShowcasePlaces(
  slug: string,
  signal?: AbortSignal,
): Promise<RoutePlacesResponse> {
  const safeSlug = encodeURIComponent(slug);
  return fetchStaticJson<RoutePlacesResponse>(
    `${SHOWCASE_BASE_PATH}/${safeSlug}/places.json`,
    signal,
  );
}
