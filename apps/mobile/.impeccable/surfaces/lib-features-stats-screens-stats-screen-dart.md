---
version: 1
slug: "lib-features-stats-screens-stats-screen-dart"
primary_target: "lib/features/stats/screens/stats_screen.dart"
related_targets: ["lib/features/photos/screens/photo_lightbox_screen.dart","lib/features/photos/widgets/route_photo_strip.dart","lib/features/photos/widgets/field_camera_button.dart","lib/features/profile/screens/sync_queue_screen.dart","lib/features/routes/widgets/planner_toolbar.dart"]
---

# Surface Brief — Ridge Mobile Stage 5 (Field Photos, Online Route Planning & Statistics)

## Scope & Mode
- **Mode:** Operate
- **Targets:** `lib/features/stats/screens/stats_screen.dart`, `lib/features/photos/screens/photo_lightbox_screen.dart`, `lib/features/photos/widgets/route_photo_strip.dart`, `lib/features/photos/widgets/field_camera_button.dart`, `lib/features/profile/screens/sync_queue_screen.dart`, `lib/features/routes/widgets/planner_toolbar.dart`
- **Audience & Job:** Self-hosted Ridge hikers capturing field photos offline while navigating or recording, inspecting and managing route galleries and map photo pins, planning multi-waypoint trail-snapped routes online directly on the topographic map, and reviewing personal hiking statistics (GOT points, ascent, distance, activity timeline, personal records, tag rankings) online or offline.
- **Constraints:** Inherits the established "The Alpine Instrument" system (`PRODUCT.md`, `DESIGN.md`, `lib/shared/ui/`). Strict visual restraint mandated by Issues #9, #51, #53 and user directive: zero decorative or healthy-state badges/pills (exception-only signaling), minimal concise Polish copy with zero filler paragraphs or GIS/developer jargon, flat shadowless docked surfaces, frosted blur strictly on floating map HUD controls, tabular `JetBrains Mono` for all telemetry and numbers, `>= 48dp` touch targets (`56dp` for primary field controls), dual Alpine Slate Dark & Daylight High-Contrast Light themes, `textScaler >= 1.3`, Reduce Motion. Direction inferred directly from GitHub Issue #34, prior UI restraint issues (#9, #51, #53), and established `DESIGN.md` under `/goal`.

## Direction contract

**THESIS:** Field photography, trail-snapped route planning, and personal hiking statistics operate as extensions of one calm, glare-free alpine instrument — tabular telemetry, direct map manipulation, and full-bleed photographic viewing with zero gamified badges, zero explanatory walls of text, and zero nested card clutter.

**OWN-WORLD:** Inherited "The Alpine Instrument" palette (Alpine Slate `#0D1014`/`#151921`/`#1E2430` + `#F97316` blaze; Daylight `#F7F8FA`/`#FFFFFF`/`#ECEFF4` + `#B23808` blaze), flat shadowless `RidgeSectionSurface` panels divided by `1px` translucent hairlines, `FrostedHudFrame` map overlays with subtle outer drop shadows, tabular `JetBrains Mono` measurements, drawn Material icons (never Unicode glyphs), quiet status washes reserved strictly for offline/error/progress exceptions, and dark basalt (`#0D1014`) photographic lightbox stage.

**STORY:** On the trail, a hiker taps the 56×56dp camera button while recording or navigating to drop an instant local photo pin offline that binds automatically to the synced route and uploads cleanly once connectivity/Wi-Fi returns; back in `Trasy`, they browse route photos, pinch-to-zoom in the Lightbox, move or clear pins, or run GPX time matching. On `Mapa`, one tap enters online route planning to tap waypoints or pick searched peaks along trails, undo/reverse legs, inspect live distance/ascent/time/GOT, and save to `/routes` (with a quiet inline offline guard when disconnected). In `Statystyki`, they scan their 2×2 hairline KPI matrix, drill from years into months on the activity bar chart, tap any personal record to open its route, and compare tag totals — online or from SQLite cache offline.

**FIRST VIEWPORT:** On `Statystyki`, flat docked `AppBar` (`Statystyki`, exception-only `Kopia lokalna` pill when cached, refresh action), compact scope/year filter row only when applicable, immediately followed by the single hairline-divided 2×2 tabular KPI surface (`Wycieczki`, `Dystans`, `Podejście`, `Punkty GOT`) and the interactive `Aktywność` bar chart above `Rekordy` and `Tagi`. On `Mapa` in planning mode, the full-bleed MapLibre canvas stays dominant under `MapSearchPill` (for adding peak/hut waypoints) and a compact bottom `PlannerToolbar` combining live tabular telemetry (`km · ↗ m · czas · GOT`) with `48dp` Undo/Reverse/Clear/Close controls and primary `Zapisz`.

**FORM:** Native Material 3 Operate screens and overlays (`StatsScreen` single-column scroll with hairline KPI matrix and custom-painted bar chart; full-screen dark `PhotoLightboxScreen`; `SyncQueueScreen` grouped flush-left list; `PlannerToolbar` & `FieldCameraButton` map HUD extensions). `seed: none (pinned)` — "Inherits The Alpine Instrument identity from apps/mobile/DESIGN.md, apps/mobile/PRODUCT.md, lib/shared/ui/, Issues #9/#51/#53 UI restraint rules, and GitHub Issue #34 specification."

**FINISH:** unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
