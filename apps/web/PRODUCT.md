# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

- **Primary users:** The self-hosted instance owner and a small, trusted group of hiking friends and family who sign in via OIDC SSO, plan and archive mountain trips together, and share routes with peer permissions (`editor` or `viewer`).
- **Administrators:** Instance owner managing active users, basemap/tile providers, and database, tile cache, and photo storage via `/admin`.

## Product Purpose

Ridge closes the full loop from planning and recording a mountain hike to holding a physical 3D-printed terrain keepsake of it. Users plan trails on a map or import GPX tracks, organize trips with elevation data, photo journals, tags, and activity statistics, and sculpt those same routes live in 3D Studio to export watertight, support-free `.stl` or multicolor AMS `.3mf` terrain reliefs and fridge magnets.

Success means a hiker can move seamlessly from trail planning and field reference on mobile to post-hike archiving, trip sharing with friends, and reliable first-try 3D prints with tracked print history and reusable studio presets.

## Positioning

Unlike standalone trail planners (which stop at a map and GPX file) or generic DEM-to-STL converters (which know nothing about a hiker's trips, routes, peaks, or print history), Ridge unifies a private collaborative hiking archive and a live browser-based WASM 3D terrain magnet studio around the same route record.

## Operating Context

- **Private self-hosted deployment:** Authenticated via OIDC SSO (e.g., Bifrost) with direct peer-list route sharing among instance users rather than public signups or social feeds.
- **In the mountains (mobile web):** Full mobile web support in the field for planning, checking routes, elevation profiles, and browsing saved hikes directly on a phone.
- **At home / workbench (desktop web):** Post-hike GPX drag-and-drop import, photo journal upload with EXIF/GPX timestamp matching and manual map pinning, statistics review, and live 3D Studio sculpting, DFM inspection, tolerance testing, and `.stl`/`.3mf` export for FDM/AMS 3D printers.
- **Multi-session collaboration:** Real-time synchronization across sessions with conflict handling when shared routes, photos, or studio settings change concurrently.

## Capabilities and Constraints

- **UI language:** Polish only for now across all user-facing UI copy (engineering and agent documentation stays in English). Multi-language UI support is not currently planned.
- **Geographic scope:** Built-in OSM hiking trail routing (`ridge-core`) and place/water datasets focus on Poland and the Slovakia/Czechia border mountain ranges (Tatras, Beskids, Sudetes/Krkonoše, etc.). GPX import and DEM terrain cutouts are expected to work more broadly beyond those borders.
- **3D printability constraints:** Exports must remain watertight, 2-manifold, and support-free for consumer FDM and multicolor AMS printers, supporting base + inlay `.stl` parts, `.3mf` bundles, tolerance-fit tests, peak markers, custom labels, and reusable presets.
- **Core routes:** Map & route workspace (`/`), activity statistics dashboard (`/dashboard`), live 3D Studio (`/studio/:id`), and admin panel (`/admin`).
- **Undecided:** Whether the product will ever open beyond private self-hosted groups (currently scoped strictly to private self-hosted use).

## Brand Commitments

- **Name:** Ridge.
- **Product framing (Polish UI):** "Planer tras górskich i studio modeli 3D."
- **Product framing (English README):** "Turn the trails you've conquered into tangible mountain keepsakes."
- **Brand mark & web icons:** Geometric Ridge `R` monogram carved by a dark basalt mountain silhouette (`#0d1014`) and Alpine Trail Orange (`#f97316`) trail blaze on Chalk Mist (`#f3f5f8`), implemented as the pure `RidgeLogo` component (`tile` and `mark` variants) alongside a full web/PWA favicon and manifest kit in `apps/web/public/`. Native iOS/Android app icon exports are kept out of the repo until a mobile client exists.

## Evidence on Hand

- Live working codebase across `apps/web`, `apps/server`, and `crates/*` (`ridge-core`, `ridge-cache`, `ridge-stl`, `ridge-stl-wasm`, `ridge-tools`), including real route planning, GPX import, photo journal, stats dashboard, and live WASM 3D Studio.
- **Absences (do not fabricate):** As a private self-hosted application, there are no public customer testimonials, press mentions, pricing tiers, or marketing benchmarks; future work must not invent them.

## Product Principles

1. **One route, map to physical keepsake:** Planning, field reference, photo memories, statistics, and 3D relief sculpting all operate on the same living route record without manual re-entry or disconnected tools.
2. **Field-capable mobile, precision desktop:** Mobile web must genuinely serve hikers planning and viewing routes in the mountains, while desktop excels at dense map editing, photo curation, and millimeter-level 3D studio sculpting.
3. **Print-ready honesty:** 3D Studio previews, measurements, DFM warnings, and tolerance tests must reflect real physical printability so exported `.stl` and `.3mf` models succeed on the first print.
4. **Quiet collaboration for a trusted circle:** Sharing, permissions (`editor`/`viewer`), and real-time sync should feel effortless among hiking companions without social-network noise or public-platform clutter.
