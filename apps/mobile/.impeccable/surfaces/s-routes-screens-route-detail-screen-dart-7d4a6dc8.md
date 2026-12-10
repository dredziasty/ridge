---
version: 1
slug: "s-routes-screens-route-detail-screen-dart-7d4a6dc8"
primary_target: "lib/features/routes/screens/route_detail_screen.dart"
related_targets: ["lib/features/routes/widgets/route_elevation_chart.dart","lib/features/routes/widgets/route_meta_sheet.dart","lib/features/routes/widgets/route_share_sheet.dart","lib/features/routes/widgets/offline_pack_download_sheet.dart","lib/features/profile/screens/offline_packs_screen.dart"]
---

# Surface Brief — Ridge Mobile Stage 3 (`RouteDetailScreen` & `OfflinePacksScreen`)

## Scope & Mode
- **Mode:** Operate
- **Targets:** `lib/features/routes/screens/route_detail_screen.dart`, `lib/features/routes/widgets/route_elevation_chart.dart`, `lib/features/routes/widgets/route_meta_sheet.dart`, `lib/features/routes/widgets/route_share_sheet.dart`, `lib/features/routes/widgets/offline_pack_download_sheet.dart`, `lib/features/profile/screens/offline_packs_screen.dart`
- **Audience & Job:** Self-hosted Ridge hikers inspecting a saved or shared route's map geometry, elevation profile, along-route peaks/saddles/huts, Naismith/GOT metrics, managing route metadata/shares/copies, and downloading or auditing per-route 1.5 km corridor offline map packs for airplane-mode mountain hikes.
- **Constraints:** Inherits the established "The Alpine Instrument" system (`PRODUCT.md`, `DESIGN.md`, `lib/shared/ui/`). Dual first-class Material 3 themes (Alpine Slate Dark & Daylight High-Contrast Light), Dynamic Color disabled, `Inter` + tabular `JetBrains Mono`, >= 48dp touch targets (56dp primary field actions), edge-to-edge safe areas, Polish UI copy only, zero 3D Studio/Admin features. Inferred directly from GitHub Issue #32 and established DESIGN.md under `/goal`.

## Direction contract

**THESIS:** Route inspection and corridor offline preparation behave like a calibrated field instrument — cartographic track preview, tabular Naismith/GOT telemetry, scrubbable elevation profile with POI landmarks, and transparent offline corridor byte budgets own the hierarchy without social-fitness chrome or nested card stacks.

**OWN-WORLD:** Inherited "The Alpine Instrument" system (Alpine Slate `#0D1014`/`#151921`/`#1E2430` + `#F97316` blaze; Daylight `#F7F8FA`/`#FFFFFF`/`#ECEFF4` + `#B23808` blaze), flat shadowless docked `RidgeSectionSurface` panels bordered by `1px` 8%/14% translucent hairlines, semantic quiet-wash status pills (`success`, `info`, `warning`, `danger`), tabular `JetBrains Mono` readouts, drawn Material vector icons, and custom-painted elevation & POI markers without Unicode glyphs.

**STORY:** A hiker taps any route in `Trasy`, immediately sees the cached route map preview, tabular distance/ascent/descent/Naismith time/GOT points, and an interactive elevation profile showing peaks, saddles, and huts; dragging across the profile reads live altitude and slope grade while syncing a marker on the map preview. Before leaving signal, they tap `Pobierz offline`, inspect the 1.5 km corridor tile count, savings vs full BBOX, and MB footprint in the confirmation sheet, track live download progress, and later manage or remove downloaded packs in `Profil -> Mapy offline` — confident the entire corridor works in airplane mode.

**FIRST VIEWPORT:** Flat docked `AppBar` with back arrow, single-line route title, offline status pill when cached, and overflow/edit trigger; immediately below, a full-bleed `220dp` edge-to-edge route map preview bordered by a `1px` hairline, followed by the `56dp` primary `Pokaż na mapie` + secondary `Nawiguj` action row and the hairline-divided tabular KPI telemetry grid (Dystans, Podejście, Zejście, Czas, GOT, Zakres wys.) above the interactive `Profil wysokości` section.

**FORM:** Native Material 3 Operate single-column scroll detail surface with full-bleed cartographic header, hairline-divided instrument KPI grid, `CustomPaint` scrubbable elevation chart, flat modal bottom sheets (`RouteMetaSheet`, `RouteShareSheet`, `OfflinePackDownloadSheet`), and grouped inset storage manager (`OfflinePacksScreen`). `seed: none (pinned)` — "Inherits The Alpine Instrument identity from apps/mobile/DESIGN.md, apps/mobile/PRODUCT.md, lib/shared/ui/, and GitHub Issue #32 specification."

**FINISH:** unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
