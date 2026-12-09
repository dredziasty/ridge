---
version: 1
slug: "lib-features-map-screens-map-screen-dart"
primary_target: "lib/features/map/screens/map_screen.dart"
related_targets: ["lib/features/routes/screens/routes_list_screen.dart"]
---

# Surface Brief — Ridge Mobile Stage 2 (`Mapa` & `Trasy`)

## Scope & Mode
- **Mode:** Operate
- **Targets:** `lib/features/map/screens/map_screen.dart`, `lib/features/routes/screens/routes_list_screen.dart`
- **Audience & Job:** Self-hosted Ridge hikers checking topographic trail context, GPS position, compass heading, and peaks/huts on a full-bleed map, and browsing cached/live saved & shared routes offline or online in Polish.
- **Constraints:** Inherits the established "The Alpine Instrument" system (`PRODUCT.md`, `apps/web/DESIGN.md`, `lib/shared/ui/`). Dual first-class Material 3 themes (Alpine Slate Dark & Daylight High-Contrast Light), Dynamic Color disabled, `Inter` + tabular `JetBrains Mono`, >= 48dp touch targets (56x56dp floating map field buttons), edge-to-edge safe areas, Polish UI copy only, zero 3D Studio/Admin features.

## Direction contract

**THESIS:** Full-bleed cartographic terrain and instant offline route telemetry own the viewport; every control behaves like a quiet, glare-free physical trail instrument rather than a social fitness feed or stacked-card dashboard.

**OWN-WORLD:** Inherited "The Alpine Instrument" palette (Alpine Slate `#0D1014`/`#151921`/`#1E2430` + `#F97316` blaze; Daylight `#F7F8FA`/`#FFFFFF`/`#ECEFF4` + `#C2410C` blaze), 1px translucent hairlines, flat shadowless docked surfaces, floating frosted-surface map HUD buttons with subtle structural drop shadow, PTTK/OSM trail colors (`#D62828`, `#1D4ED8`, `#15803D`, `#EAB308`, `#1F2937`, fallback `#FF7B00`), and tabular `JetBrains Mono` readouts.

**STORY:** A hiker opens `Mapa`, sees authenticated server-proxied basemap tiles and crisp colored vector hiking trails immediately, taps the floating search pill to fly to a peak or hut, toggles basemap/trails in the layers sheet, or cycles GPS follow and compass-heading modes with gloves; switching to `Trasy` shows cached routes instantaneously offline with SVG route thumbnails, tabular distance/ascent/photo counts, and live WebSocket updates when online.

**FIRST VIEWPORT:** On `Mapa`, edge-to-edge MapLibre canvas fills 100% of the tab; top safe-area inset holds a single floating search pill (`Szukaj szczytu, schroniska...`) plus compact active-place or offline badge when relevant; bottom-right safe-area column holds three stacked 56x56dp instrument controls (Layers, Compass/Heading, GPS Follow) with >= 8dp spacing. On `Trasy`, compact top app bar (`Trasy` + subtle live/offline status indicator), search bar + single horizontal row of four filter chips (`Wszystkie`, `Offline`, `Moje`, `Udostępnione`), followed immediately by scannable route rows with 44x44 SVG thumbnails, title, tabular `km · ↗ m · photos`, and quiet tags.

**FORM:** Native Material 3 Operate full-bleed map HUD + scannable offline-first list with bottom sheets (`LayerSelectorSheet`, `PlaceSearchSheet`). `seed: none (pinned)` — "Inherits The Alpine Instrument identity from apps/web/DESIGN.md, apps/mobile/PRODUCT.md, lib/shared/ui/, and GitHub Issue #31 specification."

**FINISH:** unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
