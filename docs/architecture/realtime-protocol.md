# Realtime WebSocket Protocol (v1)

This document defines the authenticated WebSocket synchronization contract exposed by `apps/server` (`GET /ws`) for the Svelte web client (`apps/web`) and future mobile clients.

---

## 1. Connection & Authentication

- **Endpoint:** `GET /ws` (mounted under `auth::require_auth`, so an active authenticated session is required).
- **Optional client identifier:** `GET /ws?client_id=<ephemeral_id>` (or header `X-Ridge-Client-Id: <ephemeral_id>`).
  - Format: 1–64 ASCII characters matching `[A-Za-z0-9_-]`.
  - Generate one ephemeral ID per browser tab or mobile app session (e.g., UUID v4).
- **CSWSH origin validation:**
  - If `Sec-Fetch-Site` is present (browsers), it must be `same-origin`.
  - If `Origin` is present and `RIDGE_APP_ORIGIN` is configured, it must match `RIDGE_APP_ORIGIN`.
  - Native mobile clients that omit browser `Origin` / `Sec-Fetch-Site` headers pass cleanly while remaining authenticated via session credentials.
- **Keepalive & liveness:**
  - The server sends WebSocket protocol `Ping` frames every **25 seconds**.
  - Clients may send an application-level JSON frame `{"type":"ping"}` (for example after returning from background/sleep on mobile or desktop); the server immediately replies with `{"type":"pong"}`.

---

## 2. Self-Echo Suppression (`X-Ridge-Client-Id`)

When a client performs an HTTP mutation (`POST`, `PUT`, `PATCH`, `DELETE`), it attaches:

```http
X-Ridge-Client-Id: <same ephemeral_id passed to /ws>
```

The server suppresses delivery of the resulting WS frame **only** to the WebSocket connection with that matching `client_id`:
- The originating tab/device avoids redundant HTTP refetches and mid-edit UI clobbering.
- **Other tabs/devices belonging to the same user** (different `client_id`) and **all authorized collaborators** still receive the event immediately.
- Asynchronous background events (`photo_ready`, `photo_failed`, `photo_storage_changed`) and security revocations (`session_revoked`) never exclude any client.
- If a client omits `X-Ridge-Client-Id`, all connected clients receive the event safely.

---

## 3. Audience Model

Every broadcast frame carries a server-side `EventAudience` enforced before writing to any socket:
- `Users(Vec<Uuid>)`: delivered only to the listed user IDs (e.g., route owner + `route_shares` members, or a single user across their devices).
- `Admins`: delivered only to authenticated users with `role = admin`.
- `All`: delivered to all connected authenticated users (global basemaps and system presets).

---

## 4. Event Catalog (Server -> Client)

All frames are UTF-8 JSON objects with a required string `"type"` discriminator.

### Control & Session Lifecycle

| `type` | Payload | Audience | Client Action |
|---|---|---|---|
| `pong` | `{"type":"pong"}` | Sender of `ping` | Clear pending liveness timeout |
| `resync` | `{"type":"resync"}` | Lagged socket | Re-fetch active views (`routes`, active route, active photos, `presets`, `mapConfig`, `recentPlaces`) |
| `session_revoked` | `{"type":"session_revoked","reason":"revoked"\|"account_disabled"\|"backchannel_logout"}` | Target user (server closes WS immediately after sending) | Clear local session, stop WS reconnect loop, redirect to login |

### Routes, Collaboration & Prints

| `type` | Payload | Audience | Client Action |
|---|---|---|---|
| `route_changed` | `{"type":"route_changed","route_id":"<uuid>","kind":"created"\|"meta"\|"geometry"\|"elevation"\|"prints"\|"shares","actor_user_id":"<uuid>"}` | Route members (or owner / target on share changes) | Debounced refresh of `GET /routes` (+ `GET /routes/geometries` if enabled); sync active route `access_role`; reload active route silently when not editing (or show conflict banner if local unsaved edits exist); refresh open print/share modals; invalidate Studio DEM on `geometry`/`elevation` |
| `route_removed` | `{"type":"route_removed","route_id":"<uuid>","reason":"deleted"\|"unshared"\|"left","actor_user_id":"<uuid>"}` | Prior members (delete), removed user (unshare), or leaving user's other devices (leave) | Remove route from local list/geometries/photo counts; if currently open, exit detail/Studio view cleanly and display notice |

### Route Photos

| `type` | Payload | Audience | Client Action |
|---|---|---|---|
| `photo_created` | `{"type":"photo_created","route_id":"<uuid>","photo":RoutePhotoDto}` | Route members | Upsert pending photo tile into active route gallery; increment route photo count |
| `photo_ready` | `{"type":"photo_ready","route_id":"<uuid>","photo":RoutePhotoDto}` | Route members (`exclude: none`) | Upsert ready photo (swaps skeleton to WebP thumbnail + map pin) |
| `photo_failed` | `{"type":"photo_failed","route_id":"<uuid>","photo_id":"<uuid>","error":"<msg>"}` | Route members (`exclude: none`) | Mark photo status as `failed` with error text |
| `photo_updated` | `{"type":"photo_updated","route_id":"<uuid>","photo":RoutePhotoDto}` | Route members | Upsert updated photo (pin coordinates, `location_source`, `taken_at`) |
| `photo_deleted` | `{"type":"photo_deleted","route_id":"<uuid>","photo_id":"<uuid>"}` | Route members | Remove photo from gallery/map/lightbox; decrement route photo count |
| `photos_matched` | `{"type":"photos_matched","route_id":"<uuid>","matched_count":<n>}` | Route members | Silently reload `GET /routes/{route_id}/photos` if active |

### Presets, Places, Basemaps & Admin

| `type` | Payload | Audience | Client Action |
|---|---|---|---|
| `presets_changed` | `{"type":"presets_changed","scope":"user"\|"system","preset_id":"<uuid>"}` | Owner (`user`) or `All` (`system`) | Silently reload `GET /studio/presets` if loaded |
| `recent_places_changed` | `{"type":"recent_places_changed"}` | Single user | Silently reload `GET /places/recent` |
| `map_config_changed` | `{"type":"map_config_changed"}` | `All` | Silently reload `GET /tiles/providers` |
| `photo_storage_changed` | `{"type":"photo_storage_changed"}` | `Admins` (`exclude: none`) | Debounced refresh of `GET /admin/photo-stats` |
| `admin_users_changed` | `{"type":"admin_users_changed"}` | `Admins` | Debounced refresh of `GET /admin/users` (and open share peer lists) |
| `tile_cache_changed` | `{"type":"tile_cache_changed"}` | `Admins` | Debounced refresh of `GET /tiles/cache` |
| `db_stats_changed` | `{"type":"db_stats_changed"}` | `Admins` | Debounced (1.5 s) refresh of `GET /admin/db-stats` |

---

## 5. Mobile Client Implementation Notes

1. **Reconnect backoff:** Start at `1s`, double up to `15s`, reset to `1s` on successful `open`.
2. **Foreground resume:** When the app returns from background or network connectivity changes:
   - If disconnected, reconnect immediately (skipping backoff).
   - If the socket still reports open after `>= 15s` in background, send `{"type":"ping"}` and force-reconnect if `{"type":"pong"}` is not received within `4s`.
3. **Resync on reconnect:** Whenever a reconnect succeeds or `{"type":"resync"}` arrives, silently re-fetch the route list (`GET /routes`), photo counts (`GET /routes/photo-counts`), and any currently open route/photos/presets — avoiding fragile delta sequence tracking across offline periods.
4. **Conflict-safe editing:** Never overwrite unsaved local route geometry edits on incoming `route_changed` events; prompt the user to reload or keep their draft.
5. **Per-user / per-session preferences intentionally excluded from WS push:**
   - `PUT /auth/me/map-settings` is intentionally **not** pushed over WS so mobile and desktop viewports keep independent 2D/3D and layer preferences during active sessions.
   - `PUT /routes/{id}/studio-config` is stored per `(route_id, user_id)` in `route_studio_configs` (accessible to `owner`, `editor`, and `viewer`) and intentionally **not** pushed over WS so collaborators and parallel Studio 3D sessions never overwrite each other's model parameters.
