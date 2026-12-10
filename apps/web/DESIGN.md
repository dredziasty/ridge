---
name: Ridge
description: Precision dark-mode cartography and 3D terrain studio design system.
colors:
  alpine-trail-orange: "#f97316"
  alpine-trail-orange-hover: "#fb923c"
  alpine-trail-orange-soft: "rgba(249, 115, 22, 0.16)"
  midnight-basalt: "#0d1014"
  slate-surface: "#151921"
  slate-charcoal: "#1e2430"
  slate-hover: "#262e3d"
  frosted-slate-glass: "rgba(21, 25, 33, 0.86)"
  hairline-subtle: "rgba(255, 255, 255, 0.08)"
  hairline: "rgba(255, 255, 255, 0.14)"
  hairline-strong: "rgba(255, 255, 255, 0.24)"
  chalk-mist: "#f3f5f8"
  limestone-secondary: "#b4bcc8"
  granite-muted: "#7c8594"
  pure-white: "#ffffff"
  ridge-danger: "#ef4444"
  ridge-danger-hover: "#f87171"
  ridge-danger-soft: "rgba(239, 68, 68, 0.16)"
  amber-warning: "#f59e0b"
  amber-warning-soft: "rgba(245, 158, 11, 0.16)"
  glacier-info: "#38bdf8"
  glacier-info-soft: "rgba(56, 189, 248, 0.16)"
  pine-success: "#22c55e"
  pine-success-soft: "rgba(34, 197, 94, 0.16)"
  route-orange: "#f97316"
  route-magenta: "#ec4899"
  route-cyan: "#0ea5e9"
  route-violet: "#a855f7"
  route-teal: "#14b8a6"
  route-crimson: "#ef4444"
  route-amber: "#f59e0b"
typography:
  display:
    fontFamily: "\"JetBrains Mono\", ui-monospace, SFMono-Regular, Menlo, monospace"
    fontSize: "1.25rem"
    fontWeight: 600
    lineHeight: 1.2
    fontFeature: "\"tnum\""
  headline:
    fontFamily: "Inter, system-ui, -apple-system, BlinkMacSystemFont, \"Segoe UI\", sans-serif"
    fontSize: "1.125rem"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "-0.015em"
  title:
    fontFamily: "Inter, system-ui, -apple-system, BlinkMacSystemFont, \"Segoe UI\", sans-serif"
    fontSize: "0.875rem"
    fontWeight: 600
    lineHeight: 1.3
  body:
    fontFamily: "Inter, system-ui, -apple-system, BlinkMacSystemFont, \"Segoe UI\", sans-serif"
    fontSize: "0.8125rem"
    fontWeight: 400
    lineHeight: 1.5
  label:
    fontFamily: "Inter, system-ui, -apple-system, BlinkMacSystemFont, \"Segoe UI\", sans-serif"
    fontSize: "0.6875rem"
    fontWeight: 600
    lineHeight: 1.2
    letterSpacing: "0.05em"
  telemetry:
    fontFamily: "\"JetBrains Mono\", ui-monospace, SFMono-Regular, Menlo, monospace"
    fontSize: "0.75rem"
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
    textColor: "{colors.pure-white}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "0 14px"
    height: "36px"
  button-primary-hover:
    backgroundColor: "{colors.alpine-trail-orange-hover}"
    textColor: "{colors.pure-white}"
  button-secondary:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "0 14px"
    height: "36px"
  button-secondary-hover:
    backgroundColor: "{colors.slate-hover}"
    textColor: "{colors.chalk-mist}"
  button-ghost:
    backgroundColor: "transparent"
    textColor: "{colors.limestone-secondary}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "0 10px"
    height: "28px"
  button-ghost-hover:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
  button-danger:
    backgroundColor: "{colors.ridge-danger}"
    textColor: "{colors.pure-white}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "0 14px"
    height: "36px"
  button-danger-hover:
    backgroundColor: "{colors.ridge-danger-hover}"
    textColor: "{colors.pure-white}"
  button-glass:
    backgroundColor: "{colors.frosted-slate-glass}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.label}"
    rounded: "{rounded.md}"
    padding: "0 12px"
    height: "40px"
  button-glass-hover:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
  input-field:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
    padding: "0 10px"
    height: "36px"
  segmented-control:
    backgroundColor: "{colors.midnight-basalt}"
    textColor: "{colors.granite-muted}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    padding: "2px"
  segmented-tab-active:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    rounded: "5px"
  chip-neutral:
    backgroundColor: "{colors.slate-surface}"
    textColor: "{colors.limestone-secondary}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    padding: "0 6px"
    height: "20px"
  chip-accent:
    backgroundColor: "{colors.alpine-trail-orange-soft}"
    textColor: "{colors.alpine-trail-orange}"
    typography: "{typography.label}"
    rounded: "{rounded.sm}"
    padding: "0 6px"
    height: "20px"
  card-surface:
    backgroundColor: "{colors.slate-surface}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.lg}"
    padding: "16px"
  card-elevated:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.md}"
    padding: "8px 10px"
  slider-value-pill:
    backgroundColor: "{colors.slate-charcoal}"
    textColor: "{colors.chalk-mist}"
    typography: "{typography.telemetry}"
    rounded: "{rounded.sm}"
    padding: "0 6px"
    height: "24px"
  brand-logo-tile:
    backgroundColor: "{colors.midnight-basalt}"
    textColor: "{colors.chalk-mist}"
    rounded: "{rounded.md}"
    size: "48px"
---

# Design System: Ridge

## Overview

**Creative North Star: "The Alpine Instrument"**

Ridge is designed like a precision cartographic and workshop instrument: a calm, dark slate console that steps back so topographic maps, elevation profiles, hiking photographs, and sculpted 3D terrain reliefs command the viewport. Every chrome surface is disciplined, compact, and glare-free—built for both focused post-hike CAD sculpting at a desk and legible trail reference on a phone in the mountains.

A single high-visibility trail blaze—Alpine Trail Orange—cuts through cool geological neutrals to mark primary actions, active routes, focus rings, and physical control indicators. The interface stays quiet and utilitarian: numbers snap into aligned monospace columns, controls respond with crisp tactile feedback, and every pixel earns its place by serving planning, archiving, or printability.

Ridge explicitly rejects the visual language of social fitness apps—no neon multi-color gradients, gamified achievement banners, loud marketing cards, or decorative chrome competing with the terrain.

**Key Characteristics:**
- Dark-only geological slate palette (`color-scheme: dark`) anchored by one high-contrast trail-blaze accent.
- Full-bleed map and 3D viewport canvases framed by compact, translucent HUD controls and docked precision inspectors.
- Instrument-grade typography pairing geometric sans UI labels with tabular monospace telemetry for distances, ascents, coordinates, and millimeter dimensions.
- Hybrid depth model combining flat 1px-bordered tonal surfaces for docked tools with frosted glass and structural drop shadows for map overlays.
- Compact, tactile controls modeled after physical dials and toggle switches with immediate visual state feedback.

## Colors

A dark geological slate palette engineered to stay neutral behind colorful topographic basemaps and 3D filament previews, punctuated by one signal accent and four restrained status tones.

### Primary
- **Alpine Trail Orange** (`alpine-trail-orange`): The sole brand accent—used for primary CTAs, active route highlights, active switches, slider thumb rings, keyboard focus rings, and active glass segmented tabs.
- **Alpine Trail Orange Hover** (`alpine-trail-orange-hover`): Hover state for solid primary buttons.
- **Alpine Trail Orange Soft** (`alpine-trail-orange-soft`): Translucent 16% wash paired with Alpine Trail Orange text and a 30–50% border for active states, icon wells, selected route cards, and active filter chips.

### Neutral
- **Midnight Basalt** (`midnight-basalt`): Deepest application canvas backdrop behind full-screen maps, 3D viewports, scrolling dashboards, and recessed segmented tracks.
- **Slate Surface** (`slate-surface`): Primary docked panels, sticky top bars, KPI cards, auth container, and modal shells.
- **Slate Charcoal** (`slate-charcoal`): Interactive control fill for secondary buttons, text inputs, select boxes, stat tiles, inactive switch tracks, and resting route list cards.
- **Slate Hover** (`slate-hover`): Interactive hover fill for secondary buttons, glass controls, and precision range slider tracks.
- **Frosted Slate Glass** (`frosted-slate-glass`): 86% opaque slate surface paired with `backdrop-filter: blur(12px)` for panels, toolbars, popovers, and map attribution controls floating over the live map.
- **Hairline Subtle** (`hairline-subtle`): Quiet 8% white dividers separating panel sections, header/footer rails, stat tiles, and resting list cards.
- **Hairline** (`hairline`): Standard 14% white 1px structural border defining panels, cards, inputs, modals, and floating glass surfaces.
- **Hairline Strong** (`hairline-strong`): High-definition 24% white border used on control hover states and inactive switch tracks.
- **Chalk Mist** (`chalk-mist`): High-contrast primary ink for headings, active values, telemetry numerals, and primary labels.
- **Limestone Secondary** (`limestone-secondary`): Secondary text for form labels, body copy, ghost buttons, and inactive navigation items.
- **Granite Muted** (`granite-muted`): Muted metadata, uppercase micro-labels, placeholders, units, hints, and secondary icons.
- **Pure White** (`pure-white`): Reserved strictly for crisp legibility on solid Alpine Trail Orange or Ridge Danger fills and the switch thumb knob.

### Semantic Status
- **Ridge Danger / Hover / Soft** (`ridge-danger`, `ridge-danger-hover`, `ridge-danger-soft`): Destructive actions (route deletion, leaving shared routes), validation errors, steep climb warnings (`>= 12%` grade), and error alert banners.
- **Amber Warning / Soft** (`amber-warning`, `amber-warning-soft`): Print queue tags ("Do wydruku"), DFM printability cautions, peak POI elevation markers, and remote geometry conflict notices.
- **Glacier Info / Soft** (`glacier-info`, `glacier-info-soft`): Shared route badges, viewer-only indicators, photo journal indicators, hut POI elevation markers, steep descent readouts, and real-time sync notifications.
- **Pine Success / Soft** (`pine-success`, `pine-success-soft`): Completed print badges ("Wydrukowano"), saddle POI elevation markers (unified with Ridge Mobile), route start markers, and autosave confirmation states.

### Cartographic Route Palette (Synced Web ↔ Mobile)
Defined in `apps/web/src/shared/geo/routeColors.ts` (mirrored verbatim on `apps/server` and `apps/mobile`), persisted per user in `users.map_settings` (`planning_route_color`, `display_route_color`), and synchronized in real time via `PATCH /auth/me/map-settings` and WebSocket `user_map_settings_changed`:
- **Trail Blaze Orange** (`route-orange`, `#f97316`): Default `display_route_color` for saved routes, active map overlays, elevation profiles, route thumbnails, and 3D Studio crop mini-maps.
- **Alpine Magenta** (`route-magenta`, `#ec4899`): Default `planning_route_color` for active trail-snapped route planning (`RoutePlannerTab`), chosen for zero collision with red/blue/green/yellow/black PTTK trails.
- **Glacier Cyan** (`route-cyan`, `#0ea5e9`), **Ridge Violet** (`route-violet`, `#a855f7`), **Alpine Teal** (`route-teal`, `#14b8a6`), **Crimson** (`route-crimson`, `#ef4444`), and **Amber** (`route-amber`, `#f59e0b`): Curated high-visibility alternatives surfaced alongside a custom `#rrggbb` picker inside `MapControls` (`Warstwy` → `Kolory tras`: `Planowanie` + `Wyświetlanie`) and `RoutePlannerTab`.
- **All-Routes Overview Layer Semantics:** On the global saved-routes overlay (`all-routes-line`), printed routes render in `pine-success` (`#22c55e`), planned-to-print routes render in `amber-warning` (`#f59e0b`), and regular saved routes follow the user's synced `display_route_color`.

### Named Rules
**The Cartographic Route Color Separation Rule.** Route planning (`#ec4899` default) and saved route display (`#f97316` default) are separate user-synced cartographic colors propagating consistently across MapLibre layers, elevation profiles (`ElevationChartSvg`), route thumbnails (`RouteThumbnail`), and 3D Studio crop mini-maps (`StlCropMiniMap`), while application chrome remains strictly anchored to Alpine Trail Orange and Ridge semantic tokens (never raw Tailwind palette classes like `sky-*`, `emerald-*`, `amber-*`, `violet-*`, or orphan hexes).

**The Trail Blaze Rule.** Alpine Trail Orange is reserved for primary action, active selection, and focus—never for decorative backgrounds, large card fills, or passive chrome. Like a painted trail marker on basalt rock, its clarity depends on restraint.

**The Translucent Hairline Rule.** Structural boundaries on dark slate use white alpha steps (8%, 14%, 24%) rather than opaque gray hex borders so edges adapt cleanly over both solid surfaces and blurred map tiles.

**The Quiet Status Wash Rule.** Semantic status badges, chips, and alert banners always pair a 16% tinted wash (`*-soft`) with a 30–40% matching border and full-saturation semantic ink—never full-bleed saturated banners.

## Typography

**Display Font:** `JetBrains Mono` (fallback: `ui-monospace, SFMono-Regular, Menlo, monospace`) for KPI readout figures.
**Body Font:** `Inter` (fallback: `system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif`) for all interface labels, navigation, controls, and prose.
**Label/Mono Font:** `JetBrains Mono` with `tabular-nums` (`font-variant-numeric: tabular-nums`) for every numeric measurement and technical identifier.

**Character:** Compact, legible, and free of editorial flourish. Inter keeps dense toolbars and Polish diacritics crisp at small sizes, while JetBrains Mono turns every distance, elevation gain, GOT score, date, and millimeter studio setting into scannable instrument telemetry.

### Hierarchy
- **Display** (600, `1.25rem` / `20px`, `1.2` line-height, mono + `tabular-nums`): Dashboard KPI totals (trip count, distance, ascent, GOT effort).
- **Headline** (600, `1.125rem` / `18px`, `1.25` line-height, `-0.015em` tracking): Auth card title and standalone state headings.
- **Title** (600, `0.875rem` / `14px`, `1.3` line-height): Sticky top bar page titles, active route names in 3D Studio, modal titles, and collapsed workspace trigger.
- **Body** (400–500, `0.8125rem` / `13px`, `1.5` line-height): Primary button text, input values, route card titles, navigation items, switch labels, and modal body copy.
- **Label** (500–600, `0.6875rem` / `11px`, `1.2` line-height, `+0.05em` tracking, uppercase where used as a section header): Section headers, stat tile labels, filter chips (`10px–11px`), status pills, and form hints.
- **Telemetry** (600, `0.75rem` / `12px`, `1.3` line-height, mono + `tabular-nums`): Editable slider values, route distances and ascents (`11px` in compact cards), dates, photo counts, and admin storage counts.

### Named Rules
**The Telemetry Mono Rule.** Every numeric measurement—kilometers, meters of ascent/descent, millimeters, percentages, GOT points, dates, and counters—must use monospace with `tabular-nums` so numbers align vertically and never jitter while dragging sliders or panning elevation profiles.

**The Compact Instrument Scale Rule.** Operational UI stays tightly stepped between `11px` and `20px`; hierarchy comes from weight, uppercase tracking, contrast (`chalk-mist` vs. `granite-muted`), and monospace separation rather than oversized display headings.

## Layout

Ridge operates in two complementary spatial architectures tailored to its workflows:

1. **Full-Bleed Interactive Workspaces (`/`, `/studio/:id`):** Locked to `100vw × 100vh` (`overflow: hidden`) so the topographic map or Three.js 3D viewport owns the entire screen.
   - **Map Workspace (`/`):** A floating glass sidebar (`332px` wide, capped at `calc(100vw - 24px)` on mobile) sits inset `12px` from the top, bottom, and left edges (`top-3 bottom-3 left-3`) and collapses to a compact top-left glass trigger button so the map can take 100% of a phone screen in the field. Top-right floating controls (2D/3D toggle, Layers popover, zoom) sit inset `12px` (`top-3 right-3`), aligned with a `40px` vertical control rhythm and matching `40px` compact MapLibre attribution at bottom-right.
   - **3D Studio (`/studio/:id`):** A docked `52px` (`h-13`) top bar sits above a split workbench: fluid 3D viewport on the left/top and a docked `368px` (`lg:w-[368px]`) right-hand inspector panel on desktop (`>= 1024px`), stacking vertically below the viewport on narrower screens with a dedicated mobile mode switcher row below the header (`< 768px`).
2. **Structured Analytical & Admin Pages (`/dashboard`, `/admin`):** Scrollable vertical layouts anchored by a `52px` (`h-13`) sticky blurred header (`bg-surface/90` + `backdrop-blur-md`) and a centered `max-w-6xl` (`1152px`) container with `20px` padding and `20px` section gaps. Dashboard KPIs flow in a 2-column mobile / 4-column desktop grid (`grid-cols-2 lg:grid-cols-4`, `12px` gap); Admin pairs a `224px` (`lg:w-56`) sticky left navigation rail on desktop with a horizontally scrollable pill strip on mobile/tablet.

**Spacing Rhythm:** Built on a strict 4px base unit (`4px` micro gaps, `8px` control clusters, `12px` floating insets and card grids, `14–16px` panel padding, `20px` page margins and inspector section spacing).

## Elevation & Depth

Ridge uses a **hybrid structural depth model**: docked workspace panels and page cards remain completely flat at rest, relying on stepped cool-slate tonal layering (`midnight-basalt` → `slate-surface` → `slate-charcoal` → `slate-hover`) and crisp 1px translucent hairlines to establish hierarchy. Drop shadows and frosted glass (`frosted-slate-glass` + `backdrop-filter: blur(12px)`) are reserved exclusively for surfaces that physically float above the live map canvas, 3D viewport, or page scroll plane—serving a structural separation role rather than ambient decoration.

### Shadow Vocabulary
- **Floating Panel Shadow** (`box-shadow: 0 12px 32px rgba(0, 0, 0, 0.45)`): Applied to floating map panels, glass HUD buttons, floating glass segmented controls, toast/sync banners, and compact map attribution over bright topographic tiles.
- **Popover & Modal Shadow** (`box-shadow: 0 16px 40px rgba(0, 0, 0, 0.58)`): Applied to transient top-layer overlays—popovers, context menus, and native `<dialog>` modals (paired with a dimmed `rgba(0, 0, 0, 0.65)` blurred `3px` backdrop).
- **Control Thumb Shadow** (`box-shadow: 0 1px 4px rgba(0, 0, 0, 0.5)`): Crisp tactile lift under precision slider thumbs so the indicator stays legible against the track.

### Named Rules
**The Structural Float Rule.** Docked panels, inspector tabs, and dashboard cards stay shadowless and separate via tonal steps and 1px hairlines. Drop shadows and frosted blur appear only when an element floats above another interactive surface (map, 3D scene, or modal backdrop).

## Shapes

Corner geometry follows a disciplined three-step technical progression plus full pills—rounded enough to feel refined in the hand, tight enough to read as a precision instrument rather than playful consumer chrome:

- **Controls & Recessed Inserts (`6px` / `sm`):** Standard buttons, text inputs, selects, default segmented controls, chips, stat tiles, and editable slider value pills. Inner segmented tabs step down to `5px` to preserve concentric padding inside a `6px` track.
- **Floating HUD & Interactive Cards (`10px` / `md`):** Glass floating map buttons, glass segmented controls, popovers, admin navigation items, and route list cards.
- **Primary Containers (`14px` / `lg`):** Floating map workspace sidebar, modal dialogs, dashboard KPI cards, auth card, and admin sidebar shell.
- **Full Pill (`9999px` / `full`):** Status badges, toggle switch tracks and knobs, circular precision slider thumbs (`14px` diameter with `2px` orange rim), subtle `6px` scrollbars, and optional pill chips.

Operational icons use Lucide line icons at `12–16px` inside controls (`22–24px` for empty and permission emblems), keeping stroke weights crisp and uniform across the entire interface. Brand identity uses the custom geometric **Ridge** `R` monogram (`RidgeLogo`) carved by a dark basalt mountain silhouette and a diagonal Alpine Trail Orange trail blaze; its rounded-square `tile` variant (`rx="107"` on a `512px` grid) scales concentrically to `~6px` at `28px` (`sm`) and `~10px` at `48px` (`md`).

## Components

Controls feel **compact, precise, and tactile like physical instrument dials and switches**—fast `120–150ms` state transitions, zero bouncy overshoot, and a consistent `2px` Alpine Trail Orange focus ring (`60%` opacity) for keyboard accessibility.

### Buttons
- **Shape:** Tight technical corners (`6px` default; `10px` for floating `glass` variant; `none` or `full` optional).
- **Primary:** Solid Alpine Trail Orange background with pure white text (`36px` height, `14px` horizontal padding at `md`), lightening to Alpine Trail Orange Hover on hover.
- **Secondary:** Slate Charcoal surface with Chalk Mist text and `1px` Hairline border; transitions to Slate Hover and Hairline Strong on hover.
- **Ghost:** Transparent at rest with Limestone Secondary text; reveals Slate Charcoal fill and Chalk Mist ink on hover.
- **Danger / Danger-Ghost:** Solid Ridge Danger (`#ef4444`) with white text for confirmed destructive buttons; transparent muted ink revealing Ridge Danger Soft + Ridge Danger ink on hover for subtle row actions.
- **Glass:** Frosted Slate Glass (`86%` slate + `12px` blur), `1px` Hairline border, Floating Panel Shadow, `40px` height (`lg`) to align with map toolbar height; switches to Alpine Trail Orange Soft + orange border when `active`.
- **Sizes & States:** Compact operational ladder (`xs` 24px, `sm` 28px, `md` 36px, `lg` 40px, plus square `icon-xs` through `icon-lg`); `40%` opacity and `pointer-events: none` when disabled.

### Chips & Badges
- **Chips (Interactive):** Compact `20px` (`xs`, `10px` text) or `24px` (`sm`, `11px` text) bordered buttons with `6px` corners (or pill), supporting 6 tones (`neutral`, `accent`, `success`, `warning`, `info`, `danger`). Neutral chips sit on `65%` Slate Surface with subtle border and switch to Alpine Trail Orange Soft when `active`; colored chips use 16% soft wash + 35% border and brighten subtly (`brightness(1.1)`) on hover.
- **Badges (Read-Only):** Full-pill `11px` labels (`padding: 2px 8px`) with 1px tinted border on soft semantic fills or Slate Charcoal for neutral counts.

### Cards / Containers
- **Dashboard & Admin Cards:** `14px` corners, Slate Surface background, `1px` Hairline border, shadowless, `16px` internal padding.
- **Route List Cards:** `10px` corners, `45%` Slate Charcoal fill with Hairline Subtle border, `8px 10px` padding; transitions to full Slate Charcoal + Hairline on hover, and shifts to Alpine Trail Orange Soft (`60%`) with `50%` orange border when active.
- **Stat Tiles:** Compact recessed `6px` tiles on `60%` Slate Charcoal with Hairline Subtle border, `8px 12px` padding, uppercase Granite Muted label, and bold monospace Chalk Mist value.
- **Modals & Popovers:** Modals use native `<dialog>` with `14px` corners, Slate Surface fill, `1px` Hairline border, Popover Shadow, and a `65%` dark blurred backdrop. Popovers use `10px` corners, Frosted Slate Glass fill (`12px` blur), `1px` Hairline border, and Popover Shadow.

### Inputs / Fields
- **Style:** `36px` (`md`) or `32px` (`sm`) height, `6px` corners, Slate Charcoal fill, `1px` Hairline border, `10px` horizontal padding, optional leading/trailing icon slots, and `12px` Limestone Secondary labels (stacked or inline).
- **Focus:** Border shifts to Alpine Trail Orange with a `2px` soft orange focus ring (`25%` opacity).
- **Error / Disabled:** Error state switches border and focus ring to Ridge Danger (`25%` ring) with an `11px` Ridge Danger helper line below; disabled state drops to `50%` opacity on muted fill with `not-allowed` cursor.

### Navigation
- **Sticky Page Top Bar (`/dashboard`, `/admin`, `/studio/:id`):** `52px` (`h-13`) full-width Slate Surface rail with `1px` bottom Hairline, ghost "Mapa" back button, `20px` hairline vertical divider, `28px` Alpine Trail Orange Soft icon well (`6px` radius), `14px` semibold title, and right-aligned `UserMenu`.
- **Segmented Controls:** Two variants—recessed `default` (`80%` Midnight Basalt track, `6px` radius, `2px` padding, active tab elevated in Slate Charcoal with `1px` Hairline) and floating `glass` (Frosted Slate Glass track, `10px` radius, Floating Panel Shadow, active tab in solid Alpine Trail Orange with white text).
- **Admin Sidebar Rail:** `224px` sticky left rail on desktop (horizontal scroll bar on mobile) with `10px` navigation items; active section uses Alpine Trail Orange Soft fill, `30%` orange border, orange ink, and a monospace pill counter.

### Brand Mark (`RidgeLogo`)
A pure, token-bound vector emblem in `shared/ui/RidgeLogo.svelte` expressing Ridge's cartographic identity without gradients or decorative chrome:

- **`tile` Variant (`512×512` viewBox):** Rounded Midnight Basalt square with a Slate Hover rim (`10px` stroke on `512px` grid, `rx="107"`), housing the optically centered Chalk Mist and Alpine Trail Orange `R` monogram. Mounted directly on Slate Surface containers at `48px` (`AuthPage`) and `28px` (`WorkspaceHeader`)—never nested inside an `alpine-trail-orange-soft` well.
- **`mark` Variant (`560×600` viewBox):** Transparent-background Chalk Mist and Alpine Trail Orange `R` monogram for compact floating controls over dark glass, used at `16px` inside the collapsed map workspace trigger on `MapPage`.
- **Section & Domain Icon Separation:** Sticky sub-page headers (`/dashboard`, `/admin`, `/studio/:id`) keep section-specific Lucide icons (`ChartColumn`, `Settings`, `Box`) inside `28px` `alpine-trail-orange-soft` wells so pages stay visually distinguishable, and topographic peaks keep Lucide `Mountain` icons.
- **Web & PWA Icon Kit (`apps/web/public/`):** Ships the dark rounded-tile `favicon.svg`, multi-resolution `favicon.ico` (`16/32/48px`), PNG favicons (`16–96px`), solid-square `apple-touch-icon.png` (`180×180`), monochrome `safari-pinned-tab.svg` (`#f97316` mask tint), `site.webmanifest` (`192px`/`512px` standard and maskable icons on `#0d1014`), and Windows `browserconfig.xml` / `mstile-150x150.png`.

### Precision SliderField (Signature Component)
A studio-grade dual control pairing a `5px` pill range track (`slate-hover`) and tactile `14px` Chalk Mist thumb (`2px` Alpine Trail Orange rim, scaling to `1.12×` on hover and filling solid orange at `1.18×` while dragging) with an inline editable `24px` monospace value pill (`slate-charcoal`, right-aligned `tabular-nums`, inline unit suffix, and keyboard stepping via `Arrow` / `Shift+Arrow` / `Alt+Arrow`).

## Do's and Don'ts

### Do:
- **Do** keep map and 3D canvases full-bleed and visually dominant, using Frosted Slate Glass (`rgba(21, 25, 33, 0.86)` + `12px` blur) and Floating Panel Shadow for floating overlays.
- **Do** format every numeric readout (km, m, mm, %, GOT points, counts, dates) in `JetBrains Mono` with `tabular-nums`.
- **Do** preserve the single-accent hierarchy: use Alpine Trail Orange (`#f97316`) for primary CTAs, active selections, and focus rings, and reserve semantic colors strictly for status meaning.
- **Do** keep docked surfaces shadowless, establishing separation through the four neutral surface steps (`#0d1014` → `#151921` → `#1e2430` → `#262e3d`) and white-alpha 1px hairlines.
- **Do** ensure floating panels and toolbars collapse or stack gracefully for mobile field use (e.g., collapsible `332px` map panel capped at `calc(100vw - 24px)` and scrollable mobile admin rail).

### Don't:
- **Don't** introduce light-mode surfaces, colorful decorative gradients, gamified fitness badges, or marketing-style hero bloat inside application workspaces.
- **Don't** add drop shadows to resting docked cards, inspector sections, or stat tiles—shadows are structural signals for floating layers only.
- **Don't** introduce competing brand accent hues alongside Alpine Trail Orange; secondary colors exist solely for semantic status (`danger`, `warning`, `info`, `success`).
- **Don't** render telemetry numbers in proportional sans-serif without `tabular-nums`, especially inside live sliders, elevation profiles, or KPI grids.
- **Don't** scatter raw hex colors or ad-hoc border grays in feature components when a semantic token in `shared/ui/tokens.css` exists.
- **Don't** place the `RidgeLogo` emblem inside an Alpine Trail Orange Soft (`bg-accent-soft`) icon well or substitute it with a generic Lucide `Mountain` icon; mount `tile` directly on slate surfaces and `mark` directly on dark glass controls.
