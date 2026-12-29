# Public Demo Mode & Reverse-Proxy Hardening

Ridge supports a portfolio-ready **unauthenticated showcase & sandbox demo mode** alongside its private authenticated workspace. Visitors immediately land on static curated mountain routes (with zero backend load), inspect 3D reliefs in **Studio 3D**, and export `.stl`, `.3mf`, and `.zip` bundles purely in-browser via WebAssembly. Custom route planning and GPX-to-3D terrain sampling are lazily gated behind **Cloudflare Turnstile** once per session.

---

## 1. Architecture & Resource Isolation

| Concern | Authenticated Mode | Demo Mode |
|---|---|---|
| **Basemaps, hillshade & 3D terrain tiles** | Rewritten via `/api/tiles?url=...` through `ridge-server` (`tile_cache.redb` + SW `ridge-tiles-v2`) | Fetched **directly** by the browser from CORS-enabled public HTTPS hosts (`DEMO_MAP_CONFIG`); `createTileTransformRequest(false)` bypasses `/api/tiles` completely |
| **Vector hiking trails** | Bundled static `trails.pmtiles` via `pmtiles://` (HTTP Range) | Same bundled static `trails.pmtiles` via `pmtiles://` (zero `/api/tiles/trails/*` calls) |
| **Starter showcase routes & Studio DEMs** | Saved in PostgreSQL/PostGIS | Static files under `/demo/*` (`manifest.json`, `route.json`, `places.json`, `dem.bin`) |
| **3D STL / 3MF / ZIP exports** | Browser WASM (with server fallback) | **100% browser WASM** (`ridge-stl-wasm`) |
| **Custom routing & GPX DEM cutouts** | `/api/routing`, `/api/routes/*` | Stateless `/api/demo/routing` & `/api/demo/terrain` behind signed `HttpOnly` `demo_session` cookie (Turnstile) + per-IP/per-session rate limits + separate concurrency semaphore |
| **Service Worker (`public/sw.js`)** | Caches same-origin `/api/tiles?url=...` in `ridge-tiles-v2` (bounded at 2500 entries, <= 2 MB/entry) | Never intercepts cross-origin demo tiles or relies on `/api/tiles`; relies on browser HTTP caching |
| **Browser Telemetry (`/api/telemetry/*`)** | Initialized only after `authState.status === "authenticated"` | Skipped completely (0 bytes downloaded, 0 `/api/telemetry/*` calls); server ingestion endpoints remain strictly behind `auth::require_auth` |

---

## 2. Deployment Topologies

### Option A: Demo-Only Public Deployment (Recommended for Portfolio Hosts)

Use [`docker/nginx.demo.conf`](../docker/nginx.demo.conf) so **only** the four stateless `/api/demo/*` endpoints are proxied to `ridge-server`, while all private routes (`/api/auth/*`, `/api/routes/*`, `/api/photos/*`, `/api/presets/*`, `/api/tiles*`, `/api/admin/*`, `/api/ws`, `/api/places/*`, `/api/routing*`, `/api/releases/*`, `/api/telemetry/*`, `/api/users*`) return **`404`** at the reverse-proxy layer.

You can activate `docker/nginx.demo.conf` in either of two ways:

1. **Build-time selection:**
   ```bash
   docker build -f docker/web.Dockerfile \
     --build-arg NGINX_CONF=docker/nginx.demo.conf \
     -t ridge-web:demo .
   ```
2. **Runtime volume mount (compose override):**
   ```yaml
   services:
     ridge-web:
       volumes:
         - ./nginx.demo.conf:/etc/nginx/conf.d/default.conf:ro
   ```

### Option B: Dual-Mode Deployment (Private SSO + Public Demo Fallback)

Keep [`docker/nginx.conf`](../docker/nginx.conf) and enable `RIDGE_DEMO_ENABLED=true` on `ridge-server`. Signed-in SSO users access their full private workspace, while unauthenticated visitors enter demo mode automatically. Both `nginx.conf` and `nginx.demo.conf` serve `/demo/*` with explicit `Cache-Control` headers and disable gzip for `.pmtiles` and `.bin` files so HTTP `Range` requests work cleanly.

---

## 3. Server Environment Variables (Demo Mode)

Set these in `.env` on `ridge-server` (see [`docker/.env.server.example`](../docker/.env.server.example)):

```dotenv
RIDGE_DEMO_ENABLED=true
RIDGE_DEMO_TURNSTILE_SITE_KEY=<cloudflare-turnstile-site-key>
RIDGE_DEMO_TURNSTILE_SECRET_KEY=<cloudflare-turnstile-secret-key>
RIDGE_DEMO_TURNSTILE_HOSTNAME=demo.ridge.example.com
RIDGE_DEMO_SESSION_SECRET=<at-least-32-random-bytes>
RIDGE_DEMO_SESSION_TTL_SECS=3600

# Reverse-proxy & cookie hardening (behind Cloudflare Tunnel + Nginx)
RIDGE_TRUST_PROXY=true
RIDGE_COOKIE_SECURE=true

# Optional: disable web RUM on demo-only instances
RIDGE_WEB_TELEMETRY_ENABLED=false

# Conservative compute & rate bounds (defaults shown)
RIDGE_DEMO_MAX_ROUTING_DISTANCE_KM=35
RIDGE_DEMO_MAX_TERRAIN_SPAN_KM=40
RIDGE_DEMO_MAX_TERRAIN_POINTS=2000
RIDGE_DEMO_MAX_TERRAIN_GRID=220
RIDGE_DEMO_MAX_CONCURRENT=2
RIDGE_DEMO_SESSION_RPM_PER_IP=10
RIDGE_DEMO_ROUTING_RPM_PER_IP=30
RIDGE_DEMO_ROUTING_RPM_PER_SESSION=20
RIDGE_DEMO_TERRAIN_RPM_PER_IP=10
RIDGE_DEMO_TERRAIN_RPM_PER_SESSION=6
```

---

## 4. Reverse-Proxy Limits in `docker/nginx.demo.conf`

- **Request body caps:** `client_max_body_size 2m` server-wide, tightened to `16k` on `/api/demo/config`, `/api/demo/session`, `/api/demo/routing`, and `1m` on `/api/demo/terrain` (matching `ridge-server`'s 8 KB / 256 KB limits with minimal headroom).
- **Rate limiting (`limit_req`, HTTP `429`):**
  - `GET /api/demo/config`: `30r/m`, `burst=10`
  - `POST /api/demo/session`: `10r/m`, `burst=5`
  - `GET /api/demo/routing`: `30r/m`, `burst=10`
  - `POST /api/demo/terrain`: `12r/m`, `burst=4`
- **Visitor IP extraction:** Uses `ngx_http_realip_module` (`real_ip_header CF-Connecting-IP`) for trusted loopback/private-bridge ranges so `limit_req_zone` keys on visitor IPs behind Cloudflare Tunnel. Narrow `set_real_ip_from` to the exact proxy IP/CIDR if deploying on an untrusted LAN.
- **Static caching & HTTP Range:**
  - `/demo/manifest.json`: `Cache-Control: public, max-age=300`
  - `/demo/*` (`route.json`, `places.json`, `dem.bin`): `Cache-Control: public, max-age=86400` (`gzip off` on `.bin`)
  - `/assets/*.pmtiles`: `Cache-Control: public, max-age=31536000, immutable`, `gzip off`, `application/octet-stream` (full `206 Partial Content` Range support)

---

## 5. Verification Commands

### Validate Nginx configuration syntax in Docker

```bash
docker run --rm \
  -v "$(pwd)/docker/nginx.demo.conf:/etc/nginx/conf.d/default.conf:ro" \
  nginx:stable-alpine-slim nginx -t
```

### Smoke-check a running demo-only container

```bash
# Health check -> 200
curl -i http://127.0.0.1:8080/healthz

# Private routes blocked at Nginx -> 404
for path in /api/auth/status /api/routes /api/photos /api/presets /api/tiles /api/tiles/providers /api/admin/users /api/ws /api/telemetry/config; do
  printf "%-28s -> %s\n" "$path" "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8080${path}")"
done

# Static showcase manifest -> 200 with Cache-Control
curl -sI http://127.0.0.1:8080/demo/manifest.json | grep -iE 'HTTP/|cache-control'

# PMTiles HTTP Range support -> 206 Partial Content
PMTILES=$(ls apps/web/dist/assets/trails-*.pmtiles | head -n1 | xargs basename)
curl -sI -H 'Range: bytes=0-127' "http://127.0.0.1:8080/assets/${PMTILES}" | grep -iE 'HTTP/|content-range|cache-control'
```
