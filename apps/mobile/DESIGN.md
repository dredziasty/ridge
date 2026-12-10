---
name: Ridge Mobile
description: Dual-theme outdoor cartographic instrument and offline hiking companion design system for Flutter Material 3.
colors:
  alpine-trail-orange: "#f97316"
  alpine-trail-orange-soft: "rgba(249, 115, 22, 0.16)"
  daylight-trail-orange: "#b23808"
  daylight-trail-orange-soft: "rgba(178, 56, 8, 0.10)"
  midnight-basalt: "#0d1014"
  slate-surface: "#151921"
  slate-charcoal: "#1e2430"
  slate-hover: "#262e3d"
  frosted-slate-glass: "rgba(21, 25, 33, 0.84)"
  hairline-subtle: "rgba(255, 255, 255, 0.08)"
  hairline: "rgba(255, 255, 255, 0.14)"
  hairline-strong: "rgba(255, 255, 255, 0.24)"
  chalk-mist: "#f3f5f8"
  limestone-secondary: "#b4bcc8"
  granite-muted: "#8e97a6"
  alpine-snow: "#f7f8fa"
  pure-white: "#ffffff"
  mist-surface: "#eceff4"
  quartz-hover: "#e0e5ee"
  frosted-daylight-glass: "rgba(255, 255, 255, 0.84)"
  daylight-hairline-subtle: "rgba(17, 22, 31, 0.08)"
  daylight-hairline: "rgba(17, 22, 31, 0.14)"
  daylight-hairline-strong: "rgba(17, 22, 31, 0.24)"
  obsidian-ink: "#11161f"
  basalt-secondary: "#3b4454"
  shale-muted: "#556070"
  ridge-danger: "#f87171"
  ridge-danger-solid: "#dc2626"
  ridge-danger-soft: "rgba(239, 68, 68, 0.16)"
  amber-warning: "#f59e0b"
  amber-warning-soft: "rgba(245, 158, 11, 0.16)"
  glacier-info: "#38bdf8"
  glacier-info-soft: "rgba(56, 189, 248, 0.16)"
  pine-success: "#22c55e"
  pine-success-soft: "rgba(34, 197, 94, 0.16)"
  daylight-danger: "#b91c1c"
  daylight-danger-soft: "rgba(185, 28, 28, 0.094)"
  daylight-warning: "#92400e"
  daylight-warning-soft: "rgba(146, 64, 14, 0.10)"
  daylight-info: "#075985"
  daylight-info-soft: "rgba(7, 89, 133, 0.094)"
  daylight-success: "#166534"
  daylight-success-soft: "rgba(22, 101, 52, 0.094)"
  trail-red: "#d62828"
  trail-blue: "#1d4ed8"
  trail-green: "#15803d"
  trail-yellow: "#eab308"
  trail-black: "#1f2937"
  trail-fallback: "#ff7b00"
  route-orange: "#f97316"
  route-magenta: "#ec4899"
  route-cyan: "#0ea5e9"
  route-violet: "#a855f7"
  route-teal: "#14b8a6"
  route-crimson: "#ef4444"
  route-amber: "#f59e0b"
typography:
  headline:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "-0.3px"
  headline-sm:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "-0.25px"
  title:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "17px"
    fontWeight: 600
    lineHeight: 1.3
  title-md:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "15px"
    fontWeight: 600
    lineHeight: 1.35
  title-sm:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "13px"
    fontWeight: 600
    lineHeight: 1.35
  body-lg:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.5
  body:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.5
  body-sm:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 1.45
  label-lg:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: 1.25
  label:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: "0.2px"
  label-sm:
    fontFamily: "Inter, system-ui, -apple-system, sans-serif"
    fontSize: "11px"
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: "0.4px"
  telemetry:
    fontFamily: "\"JetBrains Mono\", JetBrainsMono, ui-monospace, monospace"
    fontSize: "13px"
    fontWeight: 600
    lineHeight: 1.3
    fontFeature: "\"tnum\""
rounded:
  sm: "6px"
  md: "10px"
  lg: "14px"
  full: "9999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
components:
  button-primary:
    backgroundColor: "{colors.alpine-trail-orange}"
    textColor: "{colors.midnight-basalt}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    padding: "14px 20px"
    height: "56px"
  button-primary-light:
    backgroundColor: "{colors.daylight-trail-orange}"
    textColor: "{colors.pure-white}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    padding: "14px 20px"
    height: "56px"
  button-secondary:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    padding: "12px 16px"
    height: "48px"
  button-danger:
    backgroundColor: "{colors.ridge-danger-soft}"
    textColor: "{colors.ridge-danger}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    padding: "12px 16px"
    height: "48px"
  button-danger-solid:
    backgroundColor: "{colors.ridge-danger-solid}"
    textColor: "{colors.pure-white}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    padding: "12px 16px"
    height: "48px"
  button-ghost:
    backgroundColor: "transparent"
    textColor: "{colors.limestone-secondary}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.sm}"
    padding: "12px 14px"
    height: "48px"
  input-field:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.body-lg}"
    rounded: "{rounded.sm}"
    padding: "14px 14px"
    height: "48px"
  nav-bar:
    backgroundColor: "{colors.slate-surface}"
    textColor: "{colors.granite-muted}"
    typography: "{typography.label}"
    height: "64px"
  nav-item-active:
    backgroundColor: "transparent"
    textColor: "{colors.alpine-trail-orange}"
    typography: "{typography.label}"
  map-search-pill:
    backgroundColor: "{colors.frosted-slate-glass}"
    textColor: "{colors.granite-muted}"
    typography: "{typography.body}"
    rounded: "{rounded.lg}"
    padding: "0 6px 0 16px"
    height: "52px"
  map-hud-button:
    backgroundColor: "{colors.frosted-slate-glass}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.md}"
    size: "56px"
  map-hud-button-active:
    backgroundColor: "{colors.alpine-trail-orange}"
    textColor: "{colors.midnight-basalt}"
    rounded: "{rounded.md}"
    size: "56px"
  filter-chip:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.limestone-secondary}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    height: "48px"
  filter-chip-selected:
    backgroundColor: "{colors.alpine-trail-orange-soft}"
    textColor: "{colors.alpine-trail-orange}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    height: "48px"
  status-pill:
    backgroundColor: "{colors.amber-warning-soft}"
    textColor: "{colors.amber-warning}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    padding: "5px 10px"
  section-surface:
    backgroundColor: "{colors.slate-surface}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.lg}"
    padding: "16px"
  route-card:
    backgroundColor: "{colors.slate-surface}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.title-md}"
    rounded: "{rounded.md}"
    padding: "12px"
  route-thumbnail:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.limestone-secondary}"
    rounded: "{rounded.sm}"
    size: "48px"
  basemap-group-card:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.title-sm}"
    rounded: "{rounded.md}"
  brand-logo-tile:
    backgroundColor: "{colors.midnight-basalt}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.md}"
    size: "56px"
---

# Design System: Ridge Mobile

## Overview

**Creative North Star: "The Alpine Instrument"**

Ridge Mobile adapts the cartographic instrument philosophy of `apps/web/DESIGN.md` for one-handed outdoor trail use on Android and iOS. Topographic maps, PTTK/OSM vector hiking trails, GPS bearing readouts, and offline route records own the screen, while application chrome stays flat, quiet, and legible across both pre-dawn ridges and direct alpine sunlight.

Unlike the dark-only desktop workspace, Ridge Mobile ships two first-class Material 3 themes—**Alpine Slate** (dark default) and **Daylight High-Contrast** (light)—with Dynamic Color (Material You wallpaper tinting) explicitly disabled so brand trail-blaze accents and cartographic trail markings never shift hue or fail WCAG AA contrast. Every field control prioritizes gloved precision: `56dp` primary buttons and floating map HUD controls, `48dp` minimum tap targets across forms and navigation, bundled `Inter` UI typography paired with tabular `JetBrains Mono` telemetry, and edge-to-edge safe-area layouts.

Ridge Mobile explicitly rejects social-fitness visual clutter—no decorative multi-color gradients, gamified badges, wallpaper-tinted Material surfaces, or floating-card stacks competing with trail legibility.

**Key Characteristics:**
- Dual first-class outdoor palettes—Alpine Slate dark default and WCAG AA-verified Daylight High-Contrast light—with Dynamic Color disabled.
- Immutable PTTK/OSM vector trail palette (`#d62828`, `#1d4ed8`, `#15803d`, `#eab308`, `#1f2937`, fallback `#ff7b00`) preserved verbatim across themes with contrast-adaptive map casings.
- Glove-ready ergonomics anchored by `56×56dp` frosted map HUD buttons, `56dp` primary field CTAs, and `48×48dp` minimum touch targets.
- Bundled `Inter` sans-serif paired with tabular `JetBrains Mono` (`FontFeature.tabularFigures()`) for distances, ascents, elevations, zoom levels, counts, and URLs.
- Hybrid depth model keeping docked Material 3 surfaces flat (`elevation: 0`, zero `surfaceTintColor`) while elevating map HUD overlays with `FrostedHudFrame` blur and directional structural shadow.

## Colors

Two calibrated outdoor palettes—cool geological dark slate for low-light glare reduction and crisp snow-and-obsidian daylight neutrals for bright mountain sun—paired with one theme-calibrated trail-blaze accent, four semantic status tones, and an immutable six-color PTTK/OSM hiking trail system defined in `lib/shared/ui/ridge_tokens.dart` and `lib/shared/geo/trail_colors.dart`.

### Primary
- **Alpine Trail Orange** (`alpine-trail-orange`, `#f97316`): Primary accent in Alpine Slate dark mode for field CTAs, active navigation icons/labels, active map tracking states, focused input borders, compass north pointer, GPS puck, and active switches. Pairs with **Midnight Basalt** (`midnight-basalt`, `#0d1014`) as `onAccent` ink on solid dark-mode fills to exceed WCAG AA contrast.
- **Alpine Trail Orange Soft** (`alpine-trail-orange-soft`, `rgba(249, 115, 22, 0.16)`): 16% orange tint used for selected `FilterChip` fills, active basemap rows, highlighted `RouteThumbnail` tiles, and soft-active map HUD states.
- **Daylight Trail Orange** (`daylight-trail-orange`, `#b23808`): Darkened burnt-blaze accent in Daylight High-Contrast light mode, calibrated for >= 4.5:1 WCAG AA contrast against pure white and mist surfaces as well as solid **Pure White** (`pure-white`, `#ffffff`) `onAccent` button text.
- **Daylight Trail Orange Soft** (`daylight-trail-orange-soft`, `rgba(178, 56, 8, 0.10)`): 10% warm-blaze wash paired with `daylight-trail-orange` ink and 45–55% accent border for active light-mode pills, chips, and selected list rows.

### Neutral — Alpine Slate (Dark Default)
- **Midnight Basalt** (`midnight-basalt`, `#0d1014`): Scaffold canvas backdrop, boot splash background, map empty-tile background, `RidgeLogo` tile fill, and `onAccent` text on solid dark orange fills.
- **Slate Surface** (`slate-surface`, `#151921`): Docked `AppBar`, `NavigationBar`, `NavigationRail`, `RidgeSectionSurface`, `RouteCard`, `AlertDialog`, and modal bottom sheet backgrounds.
- **Slate Charcoal** (`slate-charcoal`, `#1e2430`): Interactive control fill for `RidgeSecondaryButton`, `RidgeTextField`, `FilterChip`, `BasemapGroupCard`, `RouteThumbnail`, `ThemeSelectorCard` track, `SnackBar`, and empty-state icon wells.
- **Slate Hover** (`slate-hover`, `#262e3d`): Highest dark tonal step used for `surfaceContainerHighest`, `RidgeSkeletonBox` pulse peak, and the `RidgeLogo` tile stroke rim.
- **Frosted Slate Glass** (`frosted-slate-glass`, `rgba(21, 25, 33, 0.84)`): Translucent dark surface paired with `12px` blur inside `FrostedHudFrame` for `MapSearchPill` and resting `MapHudControls` (stepping up to `96%` opaque when Reduce Motion disables blur).
- **Hairline Subtle / Hairline / Hairline Strong** (`hairline-subtle` 8%, `hairline` 14%, `hairline-strong` 24% white alpha): Three-tier translucent white borders separating app bars and inset rows (`8%`), cards, inputs, and sheets (`14%`), and sheet drag handles (`24%`).
- **Chalk Mist** (`chalk-mist`, `#f3f5f8`): Primary dark-mode ink for headings, titles, active input values, and telemetry figures.
- **Limestone Secondary** (`limestone-secondary`, `#b4bcc8`): Secondary dark-mode ink for body copy, ghost buttons, unselected chip text, and route telemetry strips.
- **Granite Muted** (`granite-muted`, `#8e97a6`): Muted dark-mode ink lightened specifically for mobile AA contrast on slate surfaces—used for placeholders, unselected nav labels, chevrons, and timestamps.

### Neutral — Daylight High-Contrast (Light)
- **Alpine Snow** (`alpine-snow`, `#f7f8fa`): Cool off-white scaffold canvas and light-mode map fallback backdrop that minimizes glare while letting white cards read cleanly.
- **Pure White** (`pure-white`, `#ffffff`): Primary light-mode surface for `AppBar`, `NavigationBar`, `NavigationRail`, `RidgeSectionSurface`, `RouteCard`, dialogs, modal sheets, and `onAccent` / solid-danger ink.
- **Mist Surface** (`mist-surface`, `#eceff4`): Recessed light-mode control fill for `RidgeSecondaryButton`, `RidgeTextField`, `FilterChip`, `BasemapGroupCard`, `RouteThumbnail`, and `ThemeSelectorCard` tracks.
- **Quartz Hover** (`quartz-hover`, `#e0e5ee`): Highest light neutral step for `surfaceContainerHighest` and `RidgeSkeletonBox` shimmer endpoints.
- **Frosted Daylight Glass** (`frosted-daylight-glass`, `rgba(255, 255, 255, 0.84)`): Translucent white HUD fill paired with `12px` blur over sunlit topographic tiles (`96%` opaque when Reduce Motion disables blur).
- **Daylight Hairline Subtle / Hairline / Hairline Strong** (`daylight-hairline-subtle` 8%, `daylight-hairline` 14%, `daylight-hairline-strong` 24% obsidian alpha): Cool dark translucent borders matching the exact 8%/14%/24% alpha hierarchy on light surfaces.
- **Obsidian Ink** (`obsidian-ink`, `#11161f`): Primary high-contrast dark ink for headings, route titles, and telemetry.
- **Basalt Secondary** (`basalt-secondary`, `#3b4454`): Secondary light-mode ink for body copy, labels, and route telemetry strips.
- **Shale Muted** (`shale-muted`, `#556070`): Muted light-mode ink verified for AA legibility on white and mist fills.

### Semantic Status
- **Danger** (`ridge-danger` `#f87171` / `ridge-danger-solid` `#dc2626` / `ridge-danger-soft` 16% dark; `daylight-danger` `#b91c1c` / `daylight-danger-soft` 9.4% light): Destructive logout confirmation, failed sync banners, and input validation errors. Soft fills pair with 35% tinted borders; solid destructive actions always render white ink.
- **Warning** (`amber-warning` `#f59e0b` / `amber-warning-soft` 16% dark; `daylight-warning` `#92400e` / `daylight-warning-soft` 10% light): Offline cache indicators (`Kopia lokalna`, `Offline`), GPS permission notices, and degraded map config alerts.
- **Info** (`glacier-info` `#38bdf8` / `glacier-info-soft` 16% dark; `daylight-info` `#075985` / `daylight-info-soft` 9.4% light): Shared route badges (`Wspólna`), photo counters, admin role pills, and informational notices.
- **Success** (`pine-success` `#22c55e` / `pine-success-soft` 16% dark; `daylight-success` `#166534` / `daylight-success-soft` 9.4% light): Live online session status, offline-ready route badges, and route thumbnail start markers.

### Cartographic Trails (PTTK / OSM — Theme-Invariant)
- **PTTK Red** (`trail-red`, `#d62828`): Main ridge and long-distance hiking trails.
- **PTTK Blue** (`trail-blue`, `#1d4ed8`): Long-distance regional routes.
- **PTTK Green** (`trail-green`, `#15803d`): Approach and scenic connecting trails.
- **PTTK Yellow** (`trail-yellow`, `#eab308`): Short connector and summit approach trails.
- **PTTK Black** (`trail-black`, `#1f2937`): Short access trails and steep variants; inside dark-mode legend swatches (`LayerSelectorSheet`), always framed by a `1px` `rgba(255, 255, 255, 0.50)` stroke so the dark bar stays distinct on slate.
- **Trail Fallback** (`trail-fallback`, `#ff7b00`): Unclassified or non-standard OSM trail color fallback.

### Cartographic Route Palette (Synced Web ↔ Mobile)
Defined identically in `lib/shared/ui/route_colors.dart` (`RouteColors`), `apps/web/src/shared/geo/routeColors.ts`, and `apps/server/src/auth/model.rs`, persisted per user in `users.map_settings` (`planning_route_color`, `display_route_color`), synchronized via `PATCH /auth/me/map-settings` and WebSocket `user_map_settings_changed`, and cached offline in `SharedPreferences`:
- **Trail Blaze Orange** (`route-orange`, `#f97316`): Default `display_route_color` for saved routes, active navigation overlays, elevation charts, and thumbnails.
- **Alpine Magenta** (`route-magenta`, `#ec4899`): Default `planning_route_color` for active route planning—chosen for zero visual collision with red, blue, green, yellow, and black PTTK trails.
- **Glacier Cyan** (`route-cyan`, `#0ea5e9`), **Ridge Violet** (`route-violet`, `#a855f7`), **Alpine Teal** (`route-teal`, `#14b8a6`), **Crimson** (`route-crimson`, `#ef4444`), and **Amber** (`route-amber`, `#f59e0b`): Curated high-visibility alternatives. Any custom `#rrggbb` saved on Web automatically renders as an 8th swatch (`Własny (#RRGGBB)`) on Mobile.
- **Surface Contrast Adaptation & Chart Parity:** MapLibre polylines render the exact synced hex framed by dark/light casings; Daylight light-mode elevation charts (`RouteElevationChart`, `LiveElevationSheet`, `PlannerToolbar`) and `RouteThumbnail` strokes automatically deepen bright hues via `RouteColors.adaptForChartSurface()` to maintain `>= 3:1` graphical contrast on white cards. POI semantics (`warning` peak triangle, `success` saddle diamond, `info` hut square) and stats bar opacities (`0.65` non-peak bars, `0.80` tag bars) match Ridge Web identically.

### Named Rules
**The Cartographic Route Color Separation Rule.** Route planning (`#ec4899` default) and saved route display (`#f97316` default) use separate user-synced route colors so interactive waypoint editing never collides with PTTK trail markings or underlying saved routes, while UI chrome remains anchored to Alpine/Daylight Trail Orange.

**The Trail Blaze Rule.** Alpine Trail Orange (dark) and Daylight Trail Orange (light) are reserved for primary field actions, active navigation selection, focused inputs, GPS/compass indicators, and selected states—never for decorative backgrounds or passive chrome.

**The No Dynamic Color Rule.** Material You wallpaper tinting is permanently disabled so Ridge brand tokens, WCAG AA contrast pairs (`#0d1014` on `#f97316` in dark mode; `#ffffff` on `#b23808` in light mode), and PTTK/OSM trail colors remain invariant across devices.

**The Translucent Hairline Rule.** Surface boundaries use 8%, 14%, and 24% alpha steps of pure white (Alpine Slate) or Obsidian Ink (Daylight High-Contrast) rather than opaque gray hexes so dividers adapt cleanly across solid surfaces and frosted map tiles.

**The Quiet Status Wash Rule.** Inline banners, status pills, and route metadata badges pair low-opacity semantic washes (16% dark, 9.4–10% light) with a 35% semantic border and AA-verified semantic ink—never full-bleed saturated bars.

## Typography

**Heading & UI Font:** `Inter` (bundled TTF weights 400, 500, 600, 700; fallback `system-ui, -apple-system, sans-serif`).
**Telemetry & Mono Font:** `JetBrains Mono` (`JetBrainsMono` bundled TTF weights 500, 600, 700; fallback `ui-monospace, monospace`) with `FontFeature.tabularFigures()` (`tnum`) enforced via `RidgeTokens.telemetryStyle()`.

**Character:** Disciplined, glare-free instrument typography tuned for mobile density and Polish diacritics (`ą, ć, ę, ł, ń, ó, ś, ź, ż`). Every numeric measurement, elevation, zoom level, route count, handle, and server URL snaps cleanly into aligned monospace columns. All sizes below are logical units (`1px` CSS = `1sp` Flutter at `1.0×`) and honor dynamic system font scaling (`textScaler >= 1.3`) via wrapping and `Flexible` layouts.

### Hierarchy
- **Headline** (`headline`, Inter 600, `22px`, `1.25` line-height, `-0.3px` tracking): Brand title on `LoginScreen` and `SplashScreen`.
- **Headline Small** (`headline-sm`, Inter 600, `18px`, `1.25` line-height, `-0.25px` tracking): `AlertDialog` titles and `RidgeEmptyState` headings.
- **Title Large** (`title`, Inter 600, `17px`, `1.3` line-height): `AppBar` titles (`RidgeAppBarTitle`), bottom sheet headers (`Warstwy mapy`), route summary sheet titles, and user display names.
- **Title Medium** (`title-md`, Inter 600, `15px`, `1.35` line-height): `RouteCard` route names (up to 2 lines) and `RidgeSectionSurface` section headings (`Motyw`, `Serwer`).
- **Title Small** (`title-sm`, Inter 600, `13px`, `1.35` line-height): `BasemapGroupCard` provider names, `PlaceResultRow` peak/hut names, `MapSearchPill` selected place title, and vector-trails toggle title.
- **Body Large** (`body-lg`, Inter 400, `15px`, `1.5` line-height): Editable text input values in `RidgeTextField`, route search, and place search fields.
- **Body Medium** (`body`, Inter 400, `14px`, `1.5` line-height): Primary prose in `RidgeInlineBanner`, `RidgeEmptyState`, `AlertDialog`, `SnackBar`, and `MapSearchPill` placeholder.
- **Body Small** (`body-sm`, Inter 400, `12px`, `1.45` line-height): Secondary metadata lines such as basemap attributions, place categories, and trail zoom range descriptions.
- **Label Large** (`label-lg`, Inter 600, `14px`, `1.25` line-height): Labels inside all `RidgePrimaryButton`, `RidgeSecondaryButton`, `RidgeDangerButton`, and `RidgeGhostButton` controls.
- **Label Medium** (`label`, Inter 600 active / 500 unselected nav, `12px`, `1.2` line-height, `+0.2px` tracking): `NavigationBar` and `NavigationRail` destinations, `RidgeStatusPill`, `FilterChip` text, `RidgeTextField` labels, `ThemeSelectorCard` segments, and sentence-case sheet group headings (`Topograficzne`, `Ostatnie wyszukiwania`).
- **Label Small** (`label-sm`, Inter 600, `11px`, `1.2` line-height, `+0.4px` tracking): Compact `RouteCard` metadata badges (`Offline`, `Wspólna`, tags) and input validation error lines.
- **Telemetry** (`telemetry`, JetBrains Mono 500–600, `13px` default with `11px`, `12px`, `14px`, `16px` role overrides, `1.3` line-height, `tnum`): Route distance/ascent/date strips (`12px`), zoom readouts `z16` (`11px`), peak elevations `2499 m n.p.m.` (`11px`), filter chip and photo counts (`11px`), server URLs (`13–14px`), user handles and version labels (`12px`), and profile monogram tiles (`16px`).

### Named Rules
**The Telemetry Mono Rule.** Every numeric measurement, elevation, zoom level, counter, technical handle, and server URL must render through `RidgeTokens.telemetryStyle()` (`JetBrainsMono` + `FontFeature.tabularFigures()`) so figures align cleanly and never jump during live updates.

**The Gloved Legibility Floor Rule.** Operational mobile copy stays between `11px` (`labelSmall` / compact telemetry) and `22px` (`headlineMedium`), relying on semibold weight (`600`), ink stepping (`ink` → `inkSecondary` → `inkMuted`), and monospace contrast rather than oversized hero display typography.

## Layout

Ridge Mobile runs an edge-to-edge adaptive shell with transparent Android/iOS status and navigation bars (`RidgeTheme.systemOverlayStyle`), system Predictive Back support, and four top-level destinations (`Mapa`, `Trasy`, `Statystyki`, `Profil`):

1. **Adaptive Navigation Shell (`AppShell`, `600dp` breakpoint):**
   - **Compact (`< 600dp`, phones):** Persistent bottom Material 3 `NavigationBar` (`64dp` height, flat `tokens.surface`, `1px` top `lineSubtle` border, always-visible destination labels).
   - **Medium / Expanded (`>= 600dp`, tablets & foldables):** Persistent left Material 3 `NavigationRail` inside `SafeArea(right: false)` crowned by a `26dp` bare `RidgeLogo(mark)` and separated from the active branch by a `1px` vertical `lineSubtle` divider.
2. **Full-Bleed Cartographic Workspace (`MapScreen`):**
   - MapLibre GL canvas occupies 100% of the tab behind transparent system bars.
   - A non-interactive top status-bar gradient scrim (`MediaQuery.paddingOf(context).top + 28dp` height; `72% → 36% → 0%` black in dark mode, `84% → 44% → 0%` white in light mode) preserves OS clock/battery legibility over high-contrast map tiles.
   - Inside `SafeArea` (`12dp` horizontal, `10dp` top, `12dp` bottom padding): `MapSearchPill` (`52dp` min-height) and optional status `RidgeInlineBanner` (`10dp` below) center-align up to `520dp` max width; the bottom row anchors `MapAttributionPill` at bottom-left (`12dp` right clearance) opposite the bottom-right vertical `MapHudControls` stack of three `56×56dp` buttons spaced `10dp` apart.
3. **Scrollable Lists, Forms & Modal Sheets:**
   - **Routes List (`RoutesListScreen`):** Flat `AppBar`, `16dp` horizontal margins, full-width search `TextField` (`12dp` top / `8dp` bottom padding), `48dp`-min-height horizontal `FilterChip` strip (`8dp` gaps), and pull-to-refresh `ListView` with `10dp` card spacing.
   - **Profile & Auth Screens:** Centered single-column scroll views constrained to `560dp` max width (`ProfileScreen`, `16dp` outer padding and section gaps) and `420dp` max width (`LoginScreen`, `24dp` card padding; `RidgeEmptyState`, `20dp` padding).
   - **Modal Bottom Sheets (`LayerSelectorSheet`, `PlaceSearchSheet`, route summary sheet):** `SafeArea(top: false)`, capped at `78%` (`LayerSelectorSheet`) or `82%` (`PlaceSearchSheet`, padded by `MediaQuery.viewInsetsOf(context).bottom` for the software keyboard) of viewport height.

**Touch Target & Spacing Rhythm:** Built on a strict `4dp` base grid (`4dp` `xs`, `8dp` `sm`, `12dp` `md`, `16dp` `lg`, `20dp` `xl`). Interactive targets enforce a `48×48dp` minimum floor across icon buttons, secondary/danger/ghost buttons, text fields, and chips; primary field CTAs and floating map buttons step up to `56dp` for reliable gloved operation; selectable list rows (`BasemapGroupCard`, `PlaceResultRow`) enforce `54dp` minimum height (`52dp` for `MapSearchPill` and `ThemeSelectorCard` segments).

## Elevation & Depth

Ridge Mobile uses a **hybrid structural depth model** inherited from `apps/web/DESIGN.md` and adapted for Material 3 and outdoor glare:

- **Flat Docked Surfaces:** `AppBar`, `NavigationBar`, `NavigationRail`, `Card`, `RidgeSectionSurface`, `RouteCard`, `BasemapGroupCard`, `AlertDialog`, and modal bottom sheets enforce `elevation: 0`, `scrolledUnderElevation: 0`, and `surfaceTintColor: Colors.transparent`. Hierarchy comes exclusively from the four stepped neutral tones (`canvas` → `surface` → `elevated` → `hover`) and `1px` translucent hairlines—never Material 3 purple/orange elevation washes.
- **Structural Floating Map Overlays (`FrostedHudFrame`):** Only controls floating directly above the live MapLibre canvas use backdrop blur (`ImageFilter.blur(sigmaX: 12, sigmaY: 12)`, `10` on `MapAttributionPill`) over `84%` (`80%` attribution) surface fill and a directional drop shadow. Solid-accent active HUD controls (`CameraTrackingMode.followCompass`) disable blur and rely on solid accent contrast plus shadow.
- **Reduce Motion Graceful Degradation:** Whenever `MediaQuery.disableAnimationsOf(context)` is true, `FrostedHudFrame` bypasses `BackdropFilter` blur and raises fill opacity to `96%` (`94%` on attribution) to preserve contrast without GPU blur compositing; `RidgeSkeletonBox` freezes its `1100ms` color pulse; `RidgeMapLibreCanvas` replaces `850ms` fly and `220ms` compass-ease animations with instant `moveCamera`; and `SplashScreen` holds a static progress bar.

### Shadow Vocabulary
- **Floating HUD Shadow — Dark** (`box-shadow: 0 2px 6px rgba(0, 0, 0, 0.20)`, `BlurStyle.outer`): Tight outer separation for `MapSearchPill` and `MapHudControls` over dark or dense topographic map tiles in Alpine Slate mode without muddying the translucent glass fill.
- **Floating HUD Shadow — Light** (`box-shadow: 0 2px 6px rgba(0, 0, 0, 0.09)`, `BlurStyle.outer`): Subtle outer lift for `MapSearchPill` and `MapHudControls` over sunlit tiles in Daylight High-Contrast mode.

### Named Rules
**The Structural Float Rule.** Docked bars, cards, grouped basemap lists, and bottom sheets stay completely shadowless (`elevation: 0`, `surfaceTintColor: Colors.transparent`) and separate via tonal steps and `1px` hairlines. Drop shadows and frosted blur appear exclusively on `FrostedHudFrame` controls floating over the live map.

## Shapes

Corner geometry mirrors Ridge Web's disciplined three-step technical ladder plus full pills (`RidgeTokens`), balancing tactile precision with native Material 3 touch clarity:

- **Tight Technical Controls (`6px` / `sm`):** `RidgeTextField` / `InputDecoration`, `RidgeGhostButton`, `SegmentedButton`, `FilterChip`, `RouteThumbnail`, `_RouteMetaBadge`, `MapAttributionPill`, `PlaceResultRow` leading icon tile (`36×36dp`), `ThemeSelectorCard` active segment, and `RidgeSkeletonBox`.
- **Interactive Field Controls & List Cards (`10px` / `md`):** `RidgePrimaryButton`, `RidgeSecondaryButton`, `RidgeDangerButton`, `56×56dp` `MapHudControls`, `RouteCard`, `BasemapGroupCard`, `_VectorTrailsToggleCard`, `RidgeInlineBanner`, `SnackBar`, `ThemeSelectorCard` outer track, `PlaceResultRow` touch target, and `52×52dp` profile monogram avatar.
- **Primary Containers & Sheets (`14px` / `lg`):** `RidgeSectionSurface`, `Card`, `AlertDialog`, `MapSearchPill`, top vertical corners of modal bottom sheets (`LayerSelectorSheet`, `PlaceSearchSheet`, route summary sheet), and `56×56dp` `RidgeEmptyState` icon wells.
- **Full Pill (`9999px` / `full`):** `RidgeStatusPill`, `36×4dp` modal sheet drag handles, `8×8dp` active vector-trails indicator dot, and `3dp` splash progress track.

Iconography uses crisp Material Rounded/Outlined vector icons (`18–24dp` inside controls, `12–14dp` in compact badges, `26dp` in empty states) plus dedicated `CustomPaint` vectors for `RidgeLogo`, the rotating two-tone `_CompassNeedlePainter` (`tokens.accent` north needle, `tokens.inkMuted` south tail), and `RouteThumbnail` GPS polylines—never Unicode emoji or text-glyph icons (e.g., `RouteTelemetryStrip` draws `Icons.north_east_rounded` rather than `↗`).

## Components

Controls feel **tactile, glove-ready, and mechanically clear**—generous tap dimensions, high-contrast active states, crisp Material ripple feedback bounded by matching corner radii, and zero decorative motion.

### Buttons
- **Shape:** `10px` (`radiusMd`) for filled/outlined buttons; `6px` (`radiusSm`) for `RidgeGhostButton`.
- **Primary (`RidgePrimaryButton`):** `56dp` height (full-width default, `48dp` min-width when compact), `20px` horizontal / `14px` vertical padding, `tokens.accent` fill with `tokens.onAccent` (`#0d1014` dark / `#ffffff` light) label and `18dp` icon or `18dp` loading spinner (`strokeWidth: 2`). Disabled drops fill to `40%` alpha and foreground to `70%` alpha while preserving full saturation during `isLoading`.
- **Secondary (`RidgeSecondaryButton`):** `48dp` height, `16px` horizontal / `12px` vertical padding, `tokens.elevated` fill, `tokens.ink` foreground, and `1px` `tokens.line` border.
- **Danger (`RidgeDangerButton`):** `48dp` height, `16px` horizontal / `12px` vertical padding. Default soft variant uses `tokens.dangerSoft` fill, `tokens.danger` ink, and `35%` danger border; `solid: true` (confirmed logout dialog action) uses `tokens.dangerSolid` (`#dc2626` dark / `#b91c1c` light) with `#ffffff` ink.
- **Ghost (`RidgeGhostButton`):** `48×48dp` minimum touch target, `14px` horizontal / `12px` vertical padding, transparent fill, `tokens.inkSecondary` ink; used for dialog cancel buttons and inline banner secondary actions.

### Navigation
- **Material 3 `NavigationBar` (`< 600dp`):** `64dp` height, flat `tokens.surface`, `1px` top `tokens.lineSubtle` border, `alwaysShow` labels (`12px` Inter), `24dp` outlined-to-filled icons, transparent indicator (`indicatorColor: Colors.transparent`, `overlayColor: transparent`). Active destinations signal selection exclusively through their filled icon and `tokens.accent` icon + semibold label (`tokens.inkMuted` at `500` weight when inactive)—never a pill background.
- **Material 3 `NavigationRail` (`>= 600dp`):** Flat `tokens.surface`, `26dp` `RidgeLogo(mark)` header (`12dp` top / `16dp` bottom padding), all labels shown, `useIndicator: false` with transparent indicator, filled `tokens.accent` icon and semibold label for the active destination, bordered on the right by a `1px` `tokens.lineSubtle` divider.
- **Docked `AppBar`:** Flat `tokens.surface`, `elevation: 0`, `scrolledUnderElevation: 0`, `1px` bottom `tokens.lineSubtle` divider, left-aligned `RidgeAppBarTitle` pairing a `20dp` bare `RidgeLogo(mark)` with a `10dp` gap and `titleLarge` screen title.

### Inputs / Fields
- **Style (`RidgeTextField` & `InputDecorationTheme`):** `48dp` minimum height, `6px` (`radiusSm`) corners, `tokens.elevated` fill, `1px` `tokens.line` border, `14px` horizontal and vertical padding, stacked `labelMedium` (`inkSecondary`) label `6dp` above, `bodyLarge` value (`telemetryStyle(14px)` when `monospace: true`, such as server URLs).
- **Focus & Error:** Focused border shifts to `1.5px` `tokens.accent`; error state shifts border to `tokens.danger` (`1.5px` when focused) with `labelSmall` `tokens.danger` helper text up to 3 lines.

### Chips & Status Feedback
- **Filter Chips (`RoutesListScreen`):** `48dp` padded touch target, `6px` corners, `showCheckmark: false`, `tokens.elevated` fill with `1px` `tokens.line` border at rest; selected switches to `tokens.accentSoft`, `50%` `tokens.accent` border, and `tokens.accent` ink. Each chip pairs a `labelMedium` Polish label (`Wszystkie`, `Offline`, `Moje`, `Udostępnione`) with an inline `11px` tabular monospace count.
- **Status Pills (`RidgeStatusPill`):** Full pill (`999px`), `10px` horizontal / `5px` vertical padding, Quiet Status Wash background + `35%` border, `7×7dp` circular status dot (or `14dp` icon such as `cloud_off_rounded` for `Kopia lokalna`), and `labelMedium` semantic ink. Follows exception-only signaling: healthy default states (`Online`, ready offline packs, up-to-date app version) render silently without green status pills, reserving pills for offline/warning/error conditions, active download percentages, and account role labels.
- **Inline Banners (`RidgeInlineBanner`):** `10px` corners, `14px` horizontal / `12px` top padding (`4px` bottom when an action button is present to keep total height compact around the `48dp` `RidgeGhostButton`), Quiet Status Wash surface, `18dp` semantic icon, `bodyMedium` semantic text, optional right-aligned `RidgeGhostButton` action, and `Semantics(liveRegion: true)` for `danger`/`warning` tones. When floating directly above bright topographic map tiles (`MapTopOverlay`), `opaqueBackdrop: true` composites the semantic wash over `tokens.surface` (`Color.alphaBlend(wash, tokens.surface)`) with a `55%` semantic border so warning text and action buttons always exceed WCAG AA contrast.
- **Theme Selector (`ThemeSelectorCard`):** `RidgeSectionSurface` housing a recessed `tokens.elevated` `10px` track (`4px` padding, `lineSubtle` border) with three `52dp`-tall equal segments (`Ciemny`, `Jasny`, `System`); selected segment highlights in `tokens.accentSoft` with `55%` accent border, `6px` radius, `tokens.accent` icon, and `tokens.ink` semibold label.
- **Empty & Skeleton States (`RidgeEmptyState`, `RidgeSkeletonBox`):** Centered empty state (`420dp` max width) with a `56×56dp` `tokens.elevated` `14px`-rounded icon well (`26dp` icon), `headlineSmall` title, `bodyMedium` explanation, optional `RidgeStatusPill`, and `RidgeSecondaryButton`. Tonal `RidgeSkeletonBox` (`6px` default radius) gently interpolates `elevated ↔ hover` over `1100ms` unless Reduce Motion is enabled.

### Map HUD Overlays (Signature Components)
- **`FrostedHudFrame`:** Shared translucent wrapper clipping to `radius`, applying `12px` `BackdropFilter` blur (skipped under Reduce Motion, raising fill alpha to `96%`), `1px` hairline border, and a tight outer drop shadow (`0 2px 6px` at `20%` dark / `9%` light black, `BlurStyle.outer`).
- **`MapSearchPill`:** Top-anchored floating trigger (`52dp` min-height, `520dp` max-width, `14px` corners, `84%` surface fill) showing `search_rounded` (`20dp`) and `Szukaj szczytu, schroniska...` placeholder at rest; when a peak or hut is selected, turns the search icon `tokens.accent`, stacks `titleSmall` place name above `11px` tabular telemetry (`Szczyt · 2499 m n.p.m.`), and adds a `48×48dp` clear `IconButton`.
- **`MapHudControls`:** Bottom-right vertical stack of three `56×56dp` (`10px` radius, `10dp` vertical gap) glove-ready buttons:
  1. **Layers:** `layers_outlined` (`24dp`) with an `8×8dp` `tokens.accent` indicator dot (`1.5px` `tokens.surface` ring) when vector trails are active.
  2. **Compass / Reset North:** Custom-painted `_CompassNeedlePainter` rotating opposite `cameraBearing`; shifts from neutral glass to `softAccent` (`Color.alphaBlend(accentSoft, surface 88%)` + `50%` accent border) when rotated `> 2°` off north.
  3. **GPS Tracking Cycle:** Cycles neutral `free` (`my_location_rounded`, `tokens.ink`) → `softAccent` `followGps` (`gps_fixed_rounded`, `tokens.accent`) → `solidAccent` `followCompass` (`explore_rounded`, solid `tokens.accent` fill without blur, `tokens.onAccent` icon).
- **`MapAttributionPill`:** Quiet bottom-left frosted pill (`6px` radius, `80%` surface fill, `10px` blur, `elevatedShadow: false`) surfacing active basemap attribution and opening `LayerSelectorSheet` on tap.

### Modal Sheets & Grouped Lists
- **Sheet Shell (`LayerSelectorSheet`, `PlaceSearchSheet`, route summary sheet):** Flat `tokens.surface`, `14px` top corners, `1px` top `tokens.line` border, centered `36×4dp` pill drag handle (`tokens.lineStrong`), header row with `48×48dp` dismiss/back button, and `1px` `tokens.lineSubtle` divider.
- **Vector Trails Toggle Card (`_VectorTrailsToggleCard`):** Calm `10px` `tokens.elevated` card framed by `1px` `tokens.line` (letting the Material `Switch` carry the ON/OFF signal without tinting the whole card) with `SwitchListTile` (`activeTrackColor: tokens.accent`, `activeThumbColor: tokens.onAccent`), plain Polish `Szlaki piesze` title, and an inline 5-swatch PTTK legend strip (`18×5dp` pills, `2.5px` radius, `5px` spacing; dark-mode black swatch outlined in `50%` white) when available (`Ładowanie…` while fetching map config, `Niedostępne na serwerze` when absent).
- **`BasemapGroupCard`:** Grouped inset container (`tokens.elevated`, `10px` radius, `1px` `tokens.line` border, clipped) ordering groups `Topograficzne → Standardowe → Satelitarne` with `1px` `lineSubtle` dividers indented `14px`. Each `48dp`-min-height single-line row renders only the provider name (`tokens.ink` medium at rest; `tokens.accentSoft` fill, `tokens.accent` semibold title, and trailing `20dp` `check_rounded` when selected)—omitting redundant attribution and max-zoom metadata (attribution lives on the map's `MapAttributionPill`).
- **`PlaceResultRow`:** `54dp`-min-height selectable row with a `36×36dp` `tokens.elevated` (`6px` radius) category icon tile (`tokens.accent` icon), `titleSmall` name, `bodySmall` Polish kind label, `11px` tabular elevation (`m n.p.m.`), and trailing `north_east_rounded` arrow or `48×48dp` recent-removal button.

### Cards & Route List (`RouteCard` & `RouteThumbnail`)
- **`RidgeSectionSurface`:** Shadowless `tokens.surface` container (`14px` radius, `1px` `tokens.line` border, `16px` default padding) grouping settings, auth forms, and profile cards.
- **`RouteCard`:** Shadowless `tokens.surface` card (`10px` radius, `12px` padding, `lineSubtle` border in dark mode / `line` border in light mode) combining a `48×48dp` `RouteThumbnail`, `12px` gap, `titleMedium` name (max 2 lines), `RouteTelemetryStrip` (`12px` tabular distance, `Icons.north_east_rounded` + ascent, and trip date separated by muted middle dots), trailing `20dp` chevron, and an optional wrapped metadata row (`6px` gaps) of `6px`-rounded quiet badges (`Offline`, monospace photo count, shared role, and up to 3 tags plus `+N` overflow).
- **`RouteThumbnail`:** `48×48dp` (`52dp` in summary sheet) `6px`-rounded tile (`tokens.elevated` + `lineSubtle` at rest; `tokens.accentSoft` + `45%` accent border when `highlighted`) rendering server-generated `0..44 × 0..44` SVG polyline paths via `CustomPaint` (`2.4px` scaled round stroke in `inkSecondary` or `accent`, `tokens.success` start dot, `tokens.accent` end dot unless loop distance `<= 2.5`, falling back to `route_rounded` icon when path is empty).

### Route Detail, Elevation Profile & Offline Packs (Stage 3)
- **Full-Bleed Route Map Preview & Action Row (`RouteDetailScreen`):** Docked flat `AppBar` (back navigation, single-line route title, `Kopia lokalna` warning pill when offline, `48×48dp` metadata edit action) sitting flush above a full-bleed `220dp` (`260dp` on `>= 600dp`) MapLibre track preview separated by a `1px` `tokens.lineSubtle` hairline. Directly below sits an `IntrinsicHeight` equal-height row pairing the `56dp` `RidgePrimaryButton` (`Nawiguj`) with a `RidgeSecondaryButton` (`Pokaż na mapie`) when route geometry is present.
- **Instrument Telemetry Grid (`RouteKpiGrid`):** Single flat `RidgeSectionSurface` subdivided by `1px` `tokens.lineSubtle` hairlines into a 2-column × 3-row matrix (`Dystans`, `Podejście`, `Zejście`, `Czas marszu`, `Punkty GOT`, `Wysokość`), pairing drawn `16dp` icons with `15px` tabular `JetBrains Mono` figures and `bodySmall` Polish labels.
- **Interactive Elevation Profile (`RouteElevationChart` & `ElevationProfilePainter`):** `CustomPaint` elevation curve with `tokens.accent` stroke, subtle vertical accent fill wash, `>= 11px` `MediaQuery.textScalerOf(context)`-scaled axis ticks and priority-culled POI labels, drawn geometric POI markers (amber triangle peak, green diamond saddle, glacier-blue square hut), and horizontal touch scrubbing that renders a single vertical crosshair synced to a map preview marker and an elevated tabular scrub bar (`km`, `m n.p.m.`, slope `%`, snapped POI name).
- **Along-Route POIs & Management Sheets (`RoutePlacesList`, `RouteActionsSection`, `RouteMetaSheet`, `RouteShareSheet`):** Grouped inset POI list with `36×36dp` semantic icon tiles and `accentSoft` scrub sync; quiet single-line `48dp` grouped action list (`Edytuj szczegóły`, `Udostępnij` with optional numeric badge, `Kopiuj trasę`, `Eksportuj GPX`, `Usuń trasę`/`Opuść trasę`) free of explanatory subtitles and horizontal dividers, separated instead by `4dp` container inset, `4dp` vertical row gaps, and concentric `10px` ink ripples inside the `14px` card; flat `RidgeBottomSheetShell` modals for metadata editing (`>= 48dp` tag chips with `8dp` spacing and drawn `Icons.add_rounded` icons, framed M3 switch tiles) and share management (framed `48dp` interactive role toggle with `8dp` separation from the destructive revoke button).
- **Corridor Offline Downloads, Profile & Storage Manager (`RouteOfflineSection`, `OfflinePackDownloadSheet`, `ProfileScreen`, `OfflinePacksScreen`, `UpdateSectionCard`):** Single-row `56dp` `Pobierz mapę offline` action on `RouteDetailScreen` when not downloaded, expanding into compact progress (`%` + MB + `Anuluj`) or ready (`basemap · MB` + `Odśwież`/`Usuń`) states without a green `Gotowa` pill. Pre-download confirmation modal holds the segmented zoom selector (`z13`–`z15`), vector-trails switch, and flush-right aligned tabular estimate table (`1.5 km` corridor, zoom range, tile savings, MB footprint). On `ProfileScreen`, the `Mapy offline` entry card aligns flush-left with sibling cards (no leading tick icon), `UpdateSectionCard` communicates check results solely via `RidgeInlineBanner` alerts without a header status pill, and `OfflinePacksScreen` reserves status pills strictly for active downloads (`%`) and partial/failed recovery states.

### Follow-Route Navigation, Off-Route Guard & Background GPS Recording (Stage 4)
- **Active Navigation HUD (`NavHudBar`):** Replaces `MapSearchPill` at the top safe area during active follow-route navigation (`FrostedHudFrame`, `14px` corners, `520dp` max width). Displays three uniformly scaled tabular `JetBrains Mono` columns (`Pozostało`, `Podejście` with drawn `Icons.north_east_rounded`, and remaining time + `ETA HH:MM` on aligned baselines) separated by `8dp` from `48×48dp` screen-wake-lock (`Icons.stay_current_portrait_rounded`, highlighted in `accentSoft` + `45%` accent border when active) and stop (`Icons.close_rounded`) controls (`8dp` apart). Surface shows an acquiring-GPS line (`Szukanie sygnału GPS…`) only while awaiting a fix, with zero healthy-state badges.
- **Off-Route Guard Banner (`OffRouteBanner`):** Exception-only high-contrast crimson banner (`tokens.dangerSolid` fill, opaque `#ffffff` ink exceeding WCAG AA `4.5:1`, `10px` radius, `Semantics(liveRegion: true)`) rendered directly beneath `NavHudBar` only after sustained deviation (`>= threshold`, default `45 m`, for `>= 8 s` with `accuracy <= 25 m`). Shows a dynamically rotated drawn return-direction arrow (`Icons.navigation_rounded`), `Poza trasą`, tabular return distance (`m`/`km do szlaku`), and a `48×48dp` vibration-mute toggle.
- **Collapsible Live Elevation Sheet (`LiveElevationSheet`, `LiveElevationHeader`, `LiveElevationPainter`):** Flat shadowless sheet docked flush above `NavigationBar` (`tokens.surface`, `1px` top `tokens.line` border, pill-ended `3px` progress track inset cleanly below the drag handle). Collapsed state (`>= 56dp`) shows the next landmark name and middot-separated tabular split telemetry (`distance · ↗ ascent · ETA`) or active scrub split (`+km · ↗ m · duration · ETA`). Expanded state reveals the split-colored live elevation profile (muted `inkMuted` completed trail, `tokens.accent` remaining climb, glowing current-position dot, dashed POI connector stems with elevation-preserving `1.3x`-safe labels, and horizontal touch scrubbing synced to a temporary `navScrubCoord` marker on the MapLibre canvas).
- **Recording Trigger & Active Cockpit (`RecordingStartButton`, `RecordingCockpit`):** Bottom-left floating `FrostedHudFrame` control anchored above `MapAttributionPill` without overlapping `MapHudControls` or `LiveElevationSheet`. Idle state is a `56×56dp` (`10px` radius) button housing a drawn `tokens.dangerSolid` recording dot (tap to start, long-press to open `RecordingPermissionsSheet`); active state expands horizontally into a compact `56dp`-tall cockpit showing tabular `MM:SS` / `H:MM:SS` elapsed time, `km` distance, and `48×48dp` Pause/Resume and `tokens.dangerSolid` Stop controls (`8dp` apart), while drawing the live recorded blue track polyline on the map.
- **Recording Permissions, Post-Hike Save & GPX Import Sheets (`RecordingPermissionsSheet`, `SaveRecordingSheet`, `TrackSummaryStrip`, `GpxImportSheet`):** Flat `RidgeBottomSheetShell` modals free of filler prose. `RecordingPermissionsSheet` pairs a 2-segment sampling preset switch (`Zbalansowany 8 m · 5 s` / `Oszczędny 15 m · 10 s`, active title in `tokens.ink` bold over `accentSoft`) with four concise single-line permission rows (unmet rows offering an outlined `tokens.accent` `Włącz` action) and a `56dp` `Rozpocznij nagrywanie` CTA. Non-dismissible `SaveRecordingSheet` (no top-right `X` or drag handle; Back prompts discard confirmation) pairs a 3-column tabular `TrackSummaryStrip` (`Dystans`, `Czas`, `Podejście`) with route name, trip date, tag editor, high-contrast `Wyklucz ze statystyk` switch (`switchTheme` `>= 3:1` OFF track outline), `56dp` `Zapisz trasę` primary CTA, `Eksportuj GPX` (`Icons.share_outlined`), and danger-toned `Odrzuć`. `GpxImportSheet` (launched from the quiet `Icons.file_open_outlined` `Importuj GPX` `AppBar` action on `RoutesListScreen` or Android `"Open with Ridge"` `.gpx` intents) mirrors the same summary-and-metadata structure and enqueues uploads cleanly when offline. Exception-only banners on `MapScreen` (crash-recovered draft: `Wznów` / `Zapisz` / `Odrzuć`) and `RoutesListScreen` (queued offline uploads with `Wyślij`) stay completely absent when healthy.

### Field Photos, Online Route Planning & Hiking Statistics (Stage 5)
- **Field Capture, Compact Route Photo Filmstrip, Full Gallery, Map Pins & Lightbox (`FieldCameraButton`, `RoutePhotoStrip`, `RoutePhotosGalleryScreen`, `PhotoPinLayer`, `PhotoLightboxScreen`, `PhotoPinPickerSheet`, `GpxMatchDialog`):** During active follow-route navigation or GPS recording, a single `56×56dp` `FrostedHudFrame` camera button (`Icons.photo_camera_outlined`) docks `10dp` above the bottom-left recording/attribution edge for one-tap geotagged capture without interrupting tracking. On `RouteDetailScreen`, `RoutePhotoStrip` stays strictly height-bounded as a single-row lazy horizontal filmstrip (`PhotoFilmstrip`: `104×104dp` tiles, `6px` radius, `8dp` gap, inset `16dp` inside the `RidgeSectionSurface` with `6px` rounded viewport clipping and scroll-aware `20dp` soft tonal edge fades into `tokens.surface`, capped at `12` preview tiles plus a `+N Wszystkie` end tile) so large 30–100+ photo sets never bury offline download or route management controls below; the header pairs `Zdjęcia` + muted tabular count with `48×48dp` camera-add (`Icons.add_a_photo_outlined`) and `Wszystkie ›` triggers (completely hidden when empty for read-only `viewer` users), reserving inline GPX-match prompts strictly for routes with unlocated timestamped photos and tile corner indicators strictly for pending/processing/failed exceptions—zero healthy-state badges. Tapping `Wszystkie ›` or `+N` opens `RoutePhotosGalleryScreen`, a dedicated full-viewport lazy responsive grid (`maxCrossAxisExtent: 150`, 3 columns on phone, 5+ on tablet) with flat `AppBar` count, GPX-match, and add-photo actions. `PhotoPinLayer` draws framed `34×34dp` circular thumbnails inside `48×48dp` tap targets over the MapLibre canvas (`tokens.surface` border for synced photos, `tokens.info` ring for local-pending offline captures, opening `PhotoLightboxScreen`). `PhotoLightboxScreen` uses a `#0D1014` (`RidgePalette.darkCanvas`) stage wrapped in `AnnotatedRegion<SystemUiOverlayStyle>` forcing light system-bar icons across themes, pinch-to-zoom `InteractiveViewer`, swipe `PageView`, translucent top/bottom scrims (`48×48dp` Back, Pin, Info, Delete actions), and flat `RidgeBottomSheetShell` modals for EXIF/caption inspection (`PhotoInfoSheet`), map-tapped coordinate assignment (`PhotoPinPickerSheet`), and GPX timestamp matching (`GpxMatchDialog`).
- **Unified Sync Queue (`SyncQueueScreen`):** Reached from `Profil` via a flush-left `ProfileNavEntryCard` (`Kolejka synchronizacji`) that surfaces a numeric count only when queued items exist. Houses a clean Material `SwitchListTile` (`Wysyłaj zdjęcia tylko przez Wi-Fi`), an exception-only Wi-Fi-wait `RidgeInlineBanner`, and flat `RidgeSectionSurface` rows for pending routes and pending photos with `48×48dp` retry and cancel controls plus a single `Wyślij teraz` `56dp` CTA when non-empty.
- **Online Trail-Snapped Route Planning (`PlannerStartButton`, `PlannerToolbar`, `SavePlannedRouteSheet`):** Idle `MapScreen` exposes a `56×56dp` frosted planning trigger (`Icons.alt_route_rounded`) paired with `RecordingStartButton` at bottom-left (`10dp` gap, hidden while recording or navigating). Activating planning docks a flat shadowless `PlannerToolbar` flush above `NavigationBar` (`tokens.surface`, `14px` top corners, `1px` `tokens.line` border, `2px` accent `LinearProgressIndicator` while routing). The top header pairs wrapped tabular `JetBrains Mono` telemetry (`km`, `Icons.north_east_rounded` ascent, Naismith duration, GOT points) with `48×48dp` elevation-profile toggle (`Icons.show_chart_rounded`) and close controls; the bottom row aligns `48×48dp` Undo, Reverse, and Clear controls (`8dp` gaps) opposite a `56dp` `Zapisz` `RidgePrimaryButton`, expanding a compact `76dp` `MiniElevationPainter` curve on demand. Offline attempts surface an exception-only `RidgeInlineBanner` (`Planowanie trasy wymaga połączenia z internetem.`), and saving opens a flat `SavePlannedRouteSheet` (`source: "routed"`).
- **Hiking Statistics Dashboard (`StatsScreen`, `StatsFilterBar`, `StatsKpiGrid`, `ActivityBarChart`, `RecordsList`, `TagRankingList`):** Occupies the `Statystyki` destination (`AppBar` with `RidgeAppBarTitle`—which suppresses its inline monogram on `>= 600dp` tablets where `NavigationRail` already renders `RidgeLogo`—and exception-only `Kopia lokalna` pill when served from SQLite cache). Opens with a compact filter strip combining a Material 3 `SegmentedButton` (`Wszystkie`, `Moje`, `Udostępnione`, neutral `tokens.line` outer border) and a `48dp` year sheet trigger (`Wszystkie lata` / `YYYY`) plus a quiet inline `N bez daty` muted note (never a pill/badge) when undated trips exist. Below sits a single hairline-divided `StatsKpiGrid` (2×2 on phones, 4-column horizontal band on `>= 640dp` inner width) with `18px` tabular `JetBrains Mono` totals (`Wycieczki`, `Dystans`, `Podejście`, `Punkty GOT`), an interactive `ActivityBarChart` (unified Material 3 `SegmentedButton` metric switcher `Dystans` / `Podejście` / `Wycieczki`, `>= 11px` tabular bar tops with `km`/`m` units, peak/selected highlight in `tokens.accent` and non-peak columns at `0.65` opacity, tap-a-year drilldown into horizontally scrollable `>= 48dp` monthly columns with an `Icons.arrow_back_rounded` `Wszystkie lata` reset button), a `RecordsList` of tappable `56dp`-min-height rows navigating directly to `RouteDetailScreen`, and a quiet horizontal-bar `TagRankingList` (`0.80` accent opacity) with aligned tabular route counts and distances that stack cleanly at `1.3x` font scale.

### Route Color Sync, Field Reliability & Stage 6 Visual Polish
- **Synced Route Color Swatches (`RouteColorSwatches`, `RouteColorPickerSection`):** Pure `shared/ui` circular swatch rows enforcing `48×48dp` gloved touch targets around `28–32dp` color dots with crisp `2px` `tokens.ink` selection rings, flush-right active color labels (`Planowanie` / `Wyświetlanie`), and automatic display of any custom synced `#RRGGBB` value from Web. Mounted in both `LayerSelectorSheet` (`Kolory tras` elevated card) and `RecordingSettingsScreen` (`Kolory tras na mapie`).
- **Field Recording & Navigation Settings (`RecordingSettingsScreen`, `RecordingPresetSelector`, `OffRouteThresholdSelector`, `BatteryDozeSection`):** Dedicated settings screen linked from `Profil` (`Nagrywanie i nawigacja`, dynamic subtitle e.g. `Zbalansowany · alarm 45 m`). Consolidates the `52dp` 2-segment GPS sampling preset track (`Zbalansowany 8 m · 5 s` / `Oszczędny 15 m · 10 s`), five `48dp` tabular monospace off-route alert threshold chips (`30 m`–`100 m`), concise single-line `Nie wygaszaj ekranu` and `Wysyłaj zdjęcia tylko przez Wi-Fi` switches (wrapped in transparent `Material` surfaces inside `RidgeSectionSurface` so Material ripples render cleanly), synced `Kolory tras na mapie`, and live background-GPS / Android Doze readiness rows (`WidgetsBindingObserver` refreshes on `AppLifecycleState.resumed`) with an exception-only `Wymaga uprawnień` warning pill (zero healthy-state badge) and an `Otwórz ustawienia baterii` deep link on Android (or a single iOS background-location note on iOS).
- **Stage 6 ADB Visual Audit Refinements:** Audited across all screens on `Pixel 9 Pro XL` in Alpine Slate dark, Daylight High-Contrast light, `font_scale 1.3`, tablet `NavigationRail` (`>= 600dp`), and Predictive Back. Added `opaqueBackdrop: true` to floating `MapTopOverlay` banners, flush-right alignment for route color preset names, `SafeArea(bottom: width >= 600)` on `MapScreen` so tablet HUD controls clear the system gesture bar, `Text.rich` scaling on OEM Doze copy, and automatic planner dismissal when launching follow-route navigation from `RouteDetailScreen`.

### Brand Mark (`RidgeLogo` & `RidgeAppBarTitle`)
- **`tile` Variant (`512×512` coordinate space):** Rounded Midnight Basalt (`#0d1014`) square (`rx="107"`) stroked with Slate Hover (`#262e3d`, `10` units) housing the Chalk Mist (`#f3f5f8`) and Alpine Trail Orange (`#f97316`) geometric `R` ridge monogram. Mounted directly on `SplashScreen` (`76dp`) and `LoginScreen` (`56dp`), keeping its dark basalt tile across both themes.
- **`mark` Variant (`560×600` coordinate space):** Transparent-background monogram bound dynamically to `tokens.ink` and `tokens.accent` so it adapts cleanly between Alpine Slate and Daylight High-Contrast; mounted directly at `20dp` inside `RidgeAppBarTitle` and `26dp` at the top of `NavigationRail`—never nested inside an `accentSoft` icon well.

## Do's and Don'ts

### Do:
- **Do** support both Alpine Slate (dark default) and Daylight High-Contrast (light) via `context.ridgeTokens` and `Theme.of(context)` so every screen passes WCAG AA (`>= 4.5:1` body text, `>= 3:1` UI boundaries) in pre-dawn dark and bright mountain sunlight.
- **Do** preserve `56dp` height for primary field CTAs (`RidgePrimaryButton`) and `56×56dp` for floating map HUD buttons (`MapHudControls`), with `48×48dp` as the hard touch-target floor for all other interactive controls.
- **Do** format every distance, ascent, elevation, zoom level, counter, technical handle, and server URL via `RidgeTokens.telemetryStyle()` (`JetBrainsMono` with `FontFeature.tabularFigures()`).
- **Do** keep docked Material 3 surfaces flat (`elevation: 0`, `surfaceTintColor: Colors.transparent`) and reserve `FrostedHudFrame` blur and directional drop shadows strictly for overlays floating above the MapLibre canvas.
- **Do** honor `MediaQuery.disableAnimationsOf(context)` across frosted overlays (swap blur for `96%` opaque fill), skeletons, splash progress, and map camera transitions, and allow text to wrap cleanly at `textScaler >= 1.3`.
- **Do** preserve the exact PTTK/OSM vector trail hex palette (`TrailColors`) with dark/light contrast casings and a white stroke around the black trail swatch in dark mode.

### Don't:
- **Don't** enable Material You Dynamic Color or rely on Material 3 `surfaceTintColor` overlays—wallpaper tinting breaks both brand identity and PTTK trail-color semantics.
- **Don't** place pure white text on `#f97316` in Alpine Slate dark mode or use unverified orange tints in Daylight light mode; use `tokens.onAccent` (`#0d1014` dark / `#ffffff` light) paired with `#f97316` (dark) and `#b23808` (light).
- **Don't** hard-code raw hex colors in feature screens or widgets when a semantic token in `RidgeTokens` or `TrailColors` exists.
- **Don't** nest `RidgeLogo` inside an `accentSoft` icon well or replace it with a generic mountain icon; mount `tile` directly on splash/auth surfaces and `mark` directly in `AppBar`/`NavigationRail`.
- **Don't** render numeric telemetry in proportional `Inter` without tabular figures, or use Unicode arrow/emoji glyphs (`↗`, `📷`) in place of drawn Material vector icons.
- **Don't** add a background pill or capsule indicator behind active `NavigationBar` or `NavigationRail` tabs—active destinations indicate selection exclusively via filled icons and accent-colored icon and label (`indicatorColor: Colors.transparent`, `useIndicator: false`).
- **Don't** introduce decorative gradients, social-fitness gamification chrome, or desktop-only 3D Studio/Admin views into mobile surfaces.
