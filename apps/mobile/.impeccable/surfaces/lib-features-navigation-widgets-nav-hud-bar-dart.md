---
version: 1
slug: "lib-features-navigation-widgets-nav-hud-bar-dart"
primary_target: "lib/features/navigation/widgets/nav_hud_bar.dart"
related_targets: ["lib/features/navigation/widgets/live_elevation_sheet.dart","lib/features/navigation/widgets/off_route_banner.dart","lib/features/navigation/widgets/recording_cockpit.dart","lib/features/navigation/widgets/save_recording_sheet.dart","lib/features/map/screens/map_screen.dart"]
---

# Surface Brief — Ridge Mobile Stage 4 (Active Navigation & Background GPS Recording)

## Scope & Mode
- **Mode:** Operate
- **Targets:** `lib/features/navigation/widgets/nav_hud_bar.dart`, `lib/features/navigation/widgets/live_elevation_sheet.dart`, `lib/features/navigation/widgets/off_route_banner.dart`, `lib/features/navigation/widgets/recording_cockpit.dart`, `lib/features/navigation/widgets/save_recording_sheet.dart`, `lib/features/map/screens/map_screen.dart`
- **Audience & Job:** Self-hosted Ridge hikers following a planned mountain route offline in direct sunlight or pre-dawn dark, inspecting remaining distance/ascent/ETA and split-scrubbing ahead on the elevation profile, receiving immediate off-route return guidance, recording GPS tracks reliably in the background with screen locked, and importing/exporting GPX files.
- **Constraints:** Inherits the established "The Alpine Instrument" system (`PRODUCT.md`, `DESIGN.md`, `lib/shared/ui/`). Strict visual restraint enforced from Issues #9, #51, #53 and user directive: zero redundant healthy-state badges/pills (exception-only signaling), minimal concise Polish copy with zero filler paragraphs or GIS/developer jargon, flat shadowless docked surfaces, frosted blur only on floating map HUD elements, tabular `JetBrains Mono` for all telemetry, `>= 48dp` touch targets (`56dp` primary field controls), dual Alpine Slate Dark & Daylight High-Contrast Light themes, `textScaler >= 1.3`, Reduce Motion. Inferred directly from GitHub Issue #33, prior UI restraint issues (#9, #51, #53), and established `DESIGN.md` under `/goal`.

## Direction contract

**THESIS:** Live mountain navigation and background GPS recording behave like a disciplined, glare-free alpine altimeter and compass layered minimally over the full-bleed topographic map — zero status-badge noise, zero instructional walls of text, and instant split-scrubbing between terrain and elevation profile.

**OWN-WORLD:** Inherited "The Alpine Instrument" palette (Alpine Slate `#0D1014`/`#151921`/`#1E2430` + `#F97316` blaze; Daylight `#F7F8FA`/`#FFFFFF`/`#ECEFF4` + `#B23808` blaze), `FrostedHudFrame` floating map overlays with subtle outer drop shadows, flat shadowless `RidgeBottomSheetShell` modals bordered by `1px` 8%/14% hairlines, tabular `JetBrains Mono` readouts, drawn Material icons (never Unicode glyphs), and exception-only danger/warning washes (`OffRouteBanner`, crash recovery, offline upload queue).

**STORY:** A hiker taps `Nawiguj` on `RouteDetailScreen` and immediately enters active navigation on `Mapa` with a calm top telemetry bar (remaining km, remaining ascent, remaining time + ETA, wake-lock toggle, stop), a collapsible bottom elevation sheet showing progress to the next landmark that expands into live split-scrubbing from their current GPS position to any summit or hut, and an unmistakable off-route return banner with compass arrow and distance only when they leave the trail. In parallel or standalone, one tap on the record button starts crash-safe background GPS logging with a compact live timer/distance cockpit, leading to a crisp post-hike save/GPX-export sheet and seamless offline-to-online sync.

**FIRST VIEWPORT:** During active navigation on `Mapa`, the MapLibre canvas still owns > 70% of the viewport: top safe area holds a single frosted `NavHudBar` (3 tabular telemetry columns + 48dp wake-lock & stop controls, replacing `MapSearchPill`), with `OffRouteBanner` appearing directly beneath only when off-route; bottom-right keeps the 3 stacked 56x56dp `MapHudControls`; bottom-left holds the 56x56dp record trigger or active `RecordingCockpit`; the bottom edge docks the collapsible `LiveElevationSheet` (56dp collapsed strip showing progress hairline and next landmark; expanding cleanly for split-scrubbing).

**FORM:** Native Material 3 Operate full-bleed cartographic HUD extension with collapsible live elevation sheet, exception-only off-route/recovery banners, compact recording cockpit, and flat `RidgeBottomSheetShell` modals (`SaveRecordingSheet`, `RecordingPermissionsSheet`, `GpxImportSheet`). `seed: none (pinned)` — "Inherits The Alpine Instrument identity from apps/mobile/DESIGN.md, apps/mobile/PRODUCT.md, lib/shared/ui/, Issues #9/#51/#53 UI simplicity rules, and GitHub Issue #33 specification."

**FINISH:** unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
