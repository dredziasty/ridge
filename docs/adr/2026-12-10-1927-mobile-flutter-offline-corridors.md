# ADR: Mobile Flutter Client, OIDC PKCE Auth, PMTiles Trail Tiles, Corridor Offline Packs & Synced Route Colors

- **Status:** Accepted
- **Date:** 2026-12-10
- **Issue:** #35 (and Stage 0–5 parent mobile issues)
- **Area:** `apps/mobile`, `apps/server`, `apps/web`

## Context

Ridge began as a self-hosted web application (`apps/web` + `apps/server`) focused on mountain route planning, archiving, hiking statistics, and 3D terrain relief modeling. Using the web app on mountain trails exposed four structural limitations that a browser tab cannot reliably overcome:

1. **Offline topographic maps in zero-signal terrain:** Mountain valleys and high ridges routinely lose cellular connectivity for hours. Hikers need cached topographic basemaps, PTTK/OSM vector hiking trails, route polylines, elevation profiles, and along-route POIs available instantaneously in airplane mode.
2. **Reliable locked-screen background GPS recording & follow-route navigation:** Mobile browsers throttle geolocation timers and suspend JavaScript once the screen locks, dropping GPS fixes and breaking off-route alerts.
3. **Self-hosted authentication without shipping OIDC client secrets in mobile binaries:** Ridge instances are self-hosted behind user-configured OIDC identity providers (Authelia, Pocket ID, Authentik, Keycloak). Mobile installs must authenticate against arbitrary self-hosted URLs without exposing OIDC secrets or requiring separate mobile IdP clients.
4. **Cross-platform visual & cartographic parity:** Users plan routes on desktop (`apps/web`) and follow or inspect them on mobile (`apps/mobile`). Route planning colors, saved route display colors, POI markers, and PTTK trail symbology must stay consistent and synchronized across devices.

## Decisions

### 1. Flutter + MapLibre Native (`apps/mobile`)

We chose **Flutter** with **MapLibre Native (`maplibre`)**, **Riverpod 3**, **GoRouter**, and **Drift (SQLite)** as the native mobile stack targeting Android first with full iOS readiness (`Info.plist` background/camera/photo permissions and platform guards in `lib/shared/platform/`).

- **Why:** Flutter renders consistent custom-painted instrument graphics (`ElevationProfilePainter`, `LiveElevationPainter`, `RouteThumbnail`, `RidgeLogo`, compass needle) at 60–120 fps across Android and iOS, shares a strict feature-scoped architecture (`AGENTS.md`), and gives direct platform channels for Android Foreground Service GPS recording, battery/Doze settings, and native MapLibre offline region management.
- **Rejected alternatives:**
  - *PWA / Capacitor WebView:* Unreliable background GPS under Android Doze and iOS background suspension; inferior MapLibre offline tile storage quotas and WebGL memory stability.
  - *React Native:* Higher native bridge maintenance overhead for custom canvas elevation scrubbing, MapLibre Native offline manager integration, and foreground GPS isolates.

### 2. Server-Mediated Mobile OIDC PKCE Reusing `sessions`

Authentication uses a server-mediated OAuth 2.0 **Authorization Code + PKCE (S256)** exchange over custom URL schemes (`ridge://auth/callback` for release builds; `ridge-dev://auth/callback` for debug/profile side-by-side installs):

1. Mobile generates a PKCE verifier/challenge and launches the system browser (`Custom Tabs` / `ASWebAuthenticationSession`) to `GET /auth/mobile/login`.
2. `apps/server` performs standard OIDC login against the configured provider (keeping the OIDC client secret exclusively on the server), issues a short-lived one-time mobile authorization code, and redirects to the app scheme.
3. Mobile exchanges `{code, code_verifier, device_name}` via `POST /auth/mobile/exchange` for a Bearer token persisted in Android Keystore / iOS Keychain (`flutter_secure_storage`), backed by the existing PostgreSQL `sessions` table (`auth_middleware` accepts both `Cookie` and `Authorization: Bearer`).

- **Why:** Zero OIDC client secrets in APKs/IPAs, zero extra IdP configuration for self-hosters, instant remote revocation via WebSocket `session_revoked`, and seamless offline cached session continuity when launching in airplane mode.

### 3. On-Demand MVT Trail Serving from Bundled `trails.pmtiles`

`apps/server` serves PTTK/OSM hiking trail vector tiles on demand via `GET /tiles/trails/{z}/{x}/{y}.pbf` directly from the single `data/trails.pmtiles` archive (range-indexed, gzip-compressed MVT tiles) instead of pre-extracting hundreds of thousands of `.pbf` files onto disk.

- **Why:** Single-file deployment artifact shared between `apps/web` (via `pmtiles://` / HTTP) and `apps/mobile` (via standard MapLibre vector tile URL template), near-zero server disk bloat, and identical PTTK color classification (`red`, `blue`, `green`, `yellow`, `black`, fallback orange) on both clients.

### 4. Per-Route 1.5 km Corridor Offline Packs over Global Region Sync

Offline map downloads use **per-route buffered corridors (1.5 km buffer around the route polyline)** split into tight axis-aligned bounding boxes and downloaded via MapLibre Native's `OfflineManager`, served offline through a local loopback HTTP style proxy (`OfflineStyleServer`), with pack metadata and storage accounting stored in Drift SQLite (`offline_packs` table).

- **Why:** Buffering strictly along the hiking corridor cuts tile counts and storage footprint by 60–85% compared to rectangular bounding-box downloads (and avoids gigabyte-scale regional packages), allowing hikers to download `z13`–`z15` topographic + vector trail corridors in seconds on trailhead LTE.
- **Rejected alternatives:**
  - *Single full-bbox download per route:* Wastes up to 80% of tiles on diagonal ridge traverses.
  - *Global country/voivodeship MBTiles sync:* Multi-gigabyte downloads, slow updates, and difficult attribution/provider switching across Esri, Freemap.sk, and OpenTopoMap.

### 5. Cross-Platform Synced Route Colors in `users.map_settings` JSONB

User-selected `planning_route_color` (default `#ec4899` Alpine Magenta) and `display_route_color` (default `#f97316` Trail Blaze Orange) are stored inside the existing `users.map_settings` JSONB column without requiring a schema migration:

- **Backend (`apps/server`):** `PATCH /auth/me/map-settings` merges partial patches (`Option<T>` fields) while preserving untouched desktop 3D/basemap fields, validates and normalizes `#rrggbb` hex strings, and emits `AuthLifecycleEvent::MapSettingsChanged` → WebSocket `user_map_settings_changed` (excluding the originating `X-Ridge-Client-Id` to prevent echo loops).
- **Web (`apps/web`) & Mobile (`apps/mobile`):** Both clients share an identical curated 7-color cartographic palette (`#f97316`, `#ec4899`, `#0ea5e9`, `#a855f7`, `#14b8a6`, `#ef4444`, `#f59e0b`) plus support for synced custom `#rrggbb` values. Mobile caches selections locally in `SharedPreferences` for immediate offline startup and adapts bright hues for light-mode charts (`RouteColors.adaptForChartSurface`) to preserve `>= 3:1` graphical contrast on white cards.

## Consequences

### Positive
- Complete offline-first field capability (cached routes, corridor basemaps + vector trails, SQLite-backed GPS track recording with crash recovery, offline upload queues for recorded tracks and geotagged photos).
- Single unified backend contract serving both `apps/web` and `apps/mobile` with real-time WebSocket synchronization (`route_changed`, `route_removed`, `map_config_changed`, `user_map_settings_changed`, `session_revoked`).
- Consistent "Alpine Instrument" visual language across desktop dark mode and mobile dual dark/daylight themes, verified on physical/emulated Android hardware across dark, light, `1.3x` font scaling, tablet `NavigationRail`, and Predictive Back.
- Zero OIDC secret exposure in distributed mobile binaries and zero database migrations required for route-color synchronization.

### Trade-offs & Follow-Ups
- iOS builds are configuration-ready (`Info.plist` location/background/camera/photo usage strings and `Platform.isAndroid` guards across `lib/shared/platform/`), but release signing and TestFlight packaging require a macOS Xcode build host.
- Android OEM aggressive background killers (Samsung One UI, Xiaomi HyperOS) still require user opt-in to unrestricted battery mode; Ridge mitigates this with live Doze status detection, a direct battery-settings deep link, and concise vendor instructions in `RecordingSettingsScreen`.

## Verification

- Architecture invariants enforced by `scripts/verify-architecture.py` (DAG cycle checks across Rust, TypeScript/Svelte, and Dart; `shared/ui` purity; transport isolation; production LOC budgets).
- Automated suites: Rust `cargo test`, Web `svelte-check` + `node --test` + production Vite build, Mobile `dart format` + `flutter analyze` + `flutter test` (`167` unit/widget tests).
- Manual/ADB visual verification on `Pixel 9 Pro XL` emulator across dark/light modes, `font_scale 1.3`, tablet `NavigationRail`, live navigation, online magenta route planning, and live `PATCH /auth/me/map-settings` round-trips against `ridge-server`.
