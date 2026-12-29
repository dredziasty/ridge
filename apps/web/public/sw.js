const CACHE_NAME = "ridge-tiles-v2";
const MAX_CACHE_ENTRIES = 2500;
const PRUNE_TARGET_ENTRIES = 2000;
const PRUNE_CHECK_EVERY = 50;
const MAX_TILE_ENTRY_BYTES = 2 * 1024 * 1024;
const DEFAULT_MAX_AGE_SECS = 7 * 24 * 3600;
const MIN_REVALIDATE_AGE_SECS = 60;

/** @type {Promise<Cache> | null} */
let cachePromise = null;
/**
 * Reference-counted in-flight map so duplicate requests (e.g. terrainDem +
 * hillshadeDem) coalesce onto one HTTP fetch, while still aborting cleanly
 * if every waiting caller cancels (e.g. rapid zooming).
 * @type {Map<string, { promise: Promise<Response>, controller: AbortController, waiters: number }>}
 */
const inflight = new Map();
/** @type {Set<string>} */
const revalidating = new Set();
let writesSincePrune = 0;

function getCache() {
  if (!cachePromise) {
    cachePromise = caches.open(CACHE_NAME);
  }
  return cachePromise;
}

/**
 * Only intercept same-origin authenticated tile proxy requests.
 * Demo mode fetches public basemap/DEM tiles directly from third-party HTTPS
 * hosts without routing through `/api/tiles`, letting standard browser HTTP
 * caching handle them without populating or bloating this SW cache.
 */
function isTileProxyRequest(url) {
  return (
    url.origin === self.location.origin &&
    (url.pathname === "/api/tiles" || url.pathname === "/tiles") &&
    url.searchParams.has("url")
  );
}

function isCacheableTileResponse(response) {
  if (!response || response.status !== 200) return false;
  const ct = (response.headers.get("content-type") || "").toLowerCase();
  if (
    ct.startsWith("text/") ||
    ct.includes("json") ||
    ct.includes("xml") ||
    ct.includes("html")
  ) {
    return false;
  }
  const len = response.headers.get("content-length");
  if (len === "0") return false;
  return true;
}

function isRetryableStatus(status) {
  return status === 429 || status === 502 || status === 503 || status === 504;
}

function parseMaxAgeSecs(cacheControl) {
  if (!cacheControl) return DEFAULT_MAX_AGE_SECS;
  const match = cacheControl.match(/max-age=(\d+)/i);
  if (!match) return DEFAULT_MAX_AGE_SECS;
  const parsed = Number(match[1]);
  return Number.isFinite(parsed)
    ? Math.max(MIN_REVALIDATE_AGE_SECS, parsed)
    : DEFAULT_MAX_AGE_SECS;
}

async function stampAndStore(cache, cacheKey, response) {
  const buf = await response.arrayBuffer();
  if (buf.byteLength === 0 || buf.byteLength > MAX_TILE_ENTRY_BYTES) return;

  const headers = new Headers(response.headers);
  headers.set("x-sw-cached-at", String(Date.now()));
  headers.set(
    "x-sw-max-age",
    String(parseMaxAgeSecs(headers.get("cache-control"))),
  );

  const stamped = new Response(buf, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
  await cache.put(cacheKey, stamped);
  await pruneCacheIfNeeded(cache);
}

function needsRevalidation(cachedResponse) {
  const cachedAt = Number(cachedResponse.headers.get("x-sw-cached-at") || 0);
  if (!cachedAt) return true;
  const maxAgeSecs = Number(
    cachedResponse.headers.get("x-sw-max-age") || DEFAULT_MAX_AGE_SECS,
  );
  return Date.now() - cachedAt >= maxAgeSecs * 1000;
}

function revalidateInBackground(cache, cacheKey, requestUrl, cachedResponse) {
  if (revalidating.has(cacheKey)) return;
  revalidating.add(cacheKey);

  const headers = { accept: "image/webp,*/*" };
  const etag = cachedResponse.headers.get("etag");
  if (etag) {
    headers["if-none-match"] = etag;
  }

  fetch(requestUrl, { method: "GET", headers, credentials: "same-origin" })
    .then(async (resp) => {
      if (resp.status === 304) {
        // Server confirmed tile is unchanged — refresh local TTL timestamp without re-downloading bytes.
        const current = await cache.match(cacheKey);
        if (!current) return;
        const buf = await current.arrayBuffer();
        const updatedHeaders = new Headers(current.headers);
        updatedHeaders.set("x-sw-cached-at", String(Date.now()));
        const freshCc = resp.headers.get("cache-control");
        if (freshCc) {
          updatedHeaders.set("cache-control", freshCc);
          updatedHeaders.set("x-sw-max-age", String(parseMaxAgeSecs(freshCc)));
        }
        await cache.put(
          cacheKey,
          new Response(buf, {
            status: current.status,
            statusText: current.statusText,
            headers: updatedHeaders,
          }),
        );
      } else if (isCacheableTileResponse(resp)) {
        await stampAndStore(cache, cacheKey, resp);
      }
    })
    .catch(() => {
      // Silent failure: cached copy remains usable.
    })
    .finally(() => {
      revalidating.delete(cacheKey);
    });
}

async function pruneCacheIfNeeded(cache) {
  writesSincePrune += 1;
  if (writesSincePrune % PRUNE_CHECK_EVERY !== 0) return;

  try {
    const keys = await cache.keys();
    if (keys.length <= MAX_CACHE_ENTRIES) return;
    const deleteCount = keys.length - PRUNE_TARGET_ENTRIES;
    await Promise.all(keys.slice(0, deleteCount).map((k) => cache.delete(k)));
  } catch {
    // Best-effort pruning; ignore transient storage errors.
  }
}

async function fetchWithRetry(urlStr, acceptHeader, credentials, signal) {
  const init = {
    method: "GET",
    headers: { accept: acceptHeader || "image/webp,*/*" },
    credentials,
    signal,
  };

  try {
    const first = await fetch(urlStr, init);
    if (!isRetryableStatus(first.status) || signal.aborted) {
      return first;
    }
  } catch (err) {
    if (signal.aborted) throw err;
  }

  await new Promise((r) => setTimeout(r, 350));
  if (signal.aborted) {
    throw new DOMException("Aborted", "AbortError");
  }
  return fetch(urlStr, init);
}

self.addEventListener("install", () => {
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((names) =>
        Promise.all(
          names
            .filter(
              (name) => name.startsWith("ridge-tiles-") && name !== CACHE_NAME,
            )
            .map((name) => caches.delete(name)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("message", (event) => {
  if (event.data?.type === "CLEAR_TILE_CACHE") {
    cachePromise = null;
    writesSincePrune = 0;
    revalidating.clear();
    event.waitUntil(caches.delete(CACHE_NAME));
  }
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET") return;

  const url = new URL(req.url);
  if (!isTileProxyRequest(url)) return;

  // Canonical key ignores transient query flags like foreground=true so
  // terrainDem and hillshadeDem share a single cached tile entry.
  const cacheKey = `${url.origin}${url.pathname}?url=${encodeURIComponent(
    url.searchParams.get("url") || "",
  )}`;

  event.respondWith(
    (async () => {
      const cache = await getCache();
      const cached = await cache.match(cacheKey);
      if (cached) {
        if (needsRevalidation(cached)) {
          revalidateInBackground(cache, cacheKey, req.url, cached);
        }
        return cached;
      }

      let entry = inflight.get(cacheKey);
      if (!entry) {
        const controller = new AbortController();
        const promise = fetchWithRetry(
          req.url,
          req.headers.get("accept"),
          req.credentials,
          controller.signal,
        )
          .then((response) => {
            if (isCacheableTileResponse(response)) {
              const toStore = response.clone();
              stampAndStore(cache, cacheKey, toStore).catch(() => {});
            }
            return response;
          })
          .finally(() => {
            inflight.delete(cacheKey);
          });

        entry = { promise, controller, waiters: 0 };
        inflight.set(cacheKey, entry);
      }

      entry.waiters += 1;
      let released = false;
      const releaseWaiter = () => {
        if (released) return;
        released = true;
        entry.waiters -= 1;
        if (entry.waiters <= 0) {
          entry.controller.abort();
        }
      };

      if (req.signal) {
        if (req.signal.aborted) {
          releaseWaiter();
          throw new DOMException("Aborted", "AbortError");
        }
        req.signal.addEventListener("abort", releaseWaiter, { once: true });
      }

      try {
        const response = await entry.promise;
        return response.clone();
      } finally {
        req.signal?.removeEventListener("abort", releaseWaiter);
        released = true;
      }
    })(),
  );
});
