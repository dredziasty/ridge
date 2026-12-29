import type { RequestTransformFunction } from "maplibre-gl";

/**
 * Builds a MapLibre `transformRequest` callback.
 *
 * - Authenticated mode (`useServerProxy = true`): rewrites external `https://`
 *   tile URLs through the backend `/tiles?url=...` proxy with session cookies so
 *   server-side caching and SSRF host allowlisting apply.
 * - Demo mode (`useServerProxy = false`): bypasses the `/tiles` proxy entirely
 *   so public basemap, hillshade, and DEM tiles are fetched directly from
 *   browser-friendly CORS-enabled origins without touching `tile_cache.redb`.
 */
export function buildTileTransformRequest(
  apiUrl: string,
  useServerProxy = true,
): RequestTransformFunction {
  if (!useServerProxy) {
    return () => undefined;
  }

  const normalizedBase = apiUrl.replace(/\/+$/, "");
  return (url) => {
    if (url.startsWith("https://")) {
      return {
        url: `${normalizedBase}/tiles?url=${encodeURIComponent(url)}`,
        credentials: "include",
      };
    }
    return undefined;
  };
}
