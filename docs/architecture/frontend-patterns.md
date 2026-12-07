# Frontend Architecture Patterns (`apps/web`)

This document defines the feature-scoped layout, file size limits, layer isolation, and acyclicity rules for the Svelte 5 web app (`apps/web`).

---

## 1. Feature-Scoped Directory Layout (`apps/web/src/`)

Code is organized by domain feature rather than flat technical buckets (`lib/*.ts`, `lib/state/*`, `lib/components/*`), using the `@/*` path alias mapped to `./src/*`:

```text
apps/web/src/
├── main.ts
├── App.svelte
├── app.css                         # Global resets/base rules only (no private UI component styles)
├── router.ts                       # Route configuration (lazy page imports, zero cycles)
├── lib/wasm/ridge-stl/             # Generated wasm-pack output (`just build-wasm`)
├── shared/
│   ├── api/                        # apiClient.ts (ApiError, apiFetch, apiJson, API_URL), download.ts
│   ├── geo/                        # distance, elevationStats, routeTrim, routeLegs, polyline, gpx, mapProtocol, mapStyles, trailsAsset
│   ├── navigation/                 # appRoutes.ts + navigation adapter (zero page imports -> no router cycles)
│   └── ui/                         # 100% PURE Design System (Button, Modal, SliderField, tokens.css, ...)
└── features/
    ├── auth/                       # api/, model/, state/, components/ (AuthPage, UserMenu)
    ├── map/                        # api/ (tilesApi, placesApi), model/, state/, lib/, components/ (MapPage, MapView, MapControls, PlaceSearchBar, DrawDock)
    ├── routes/                     # api/ (routesApi, routingApi), model/, state/ (editor, collection, profile, gpx, persistence, segmentFetcher), components/ (MapWorkspacePanel + workspace/, ElevationProfileBar + elevation/, RoutePrintsModal, RouteShareModal, RouteThumbnail)
    ├── studio/                     # api/ (studioApi, demDecoder, presetsApi), model/ (studioTypes, studioMath, presetConfig, labelsAndMarkers, studioKeybindings, studioSnapshot), state/ (studioConfig, studioTerrain, studioExport, studioPrintPrompt, presets, history), engine/ (scene, sceneCamera, sceneMeshes, sceneInteraction, sceneRaycastHelpers, previewScheduler, overlays/*, raycastGrid, raycastAccel, cropFootprint, cropMiniMapLayers, dfm, wasm, worker, workerTypes), components/ (StudioPage, StudioTopBar, StudioViewport, StudioPrintLogBanner, StlControlsPanel + tabs/, StlPresetBar + presets/, StlCropMiniMap, HUD)
    └── admin/                      # api/ (adminApi), model/, state/, lib/, components/ (AdminPage + section components & unified ProviderFormModal)
```

---

## 2. Layer Boundary Rules in `apps/web`

1. **`shared/ui/` must remain 100% pure:**
   - May import only `svelte`, `@lucide/svelte`, and sibling files inside `shared/ui/`.
   - **FORBIDDEN:** importing anything from `features/`, `shared/api/`, `shared/geo/`, `shared/navigation/`, or `router.ts`.
   - **FORBIDDEN:** raw `<button>` elements outside the allowlisted interactive primitives in `shared/ui/` (`Button`, `Pressable`, `Chip`, `Switch`, `SegmentedControl`, `ColorSwatches`, `ActionMenu`). Feature components and non-primitive UI wrappers (e.g. `Modal`) must compose `Button`, `Pressable`, `Chip`, or `SegmentedControl` instead (enforced by `just verify-arch`).
   - UI component styles (e.g. `.ridge-range` for `SliderField`) live in `shared/ui/tokens.css`, never in `src/app.css`.
2. **Strict dependency direction (DAG):**
   ```text
   router.ts -> features/*/components/* -> features/*/state/* -> features/*/api/* -> shared/api/
                                        \-> features/*/model/*  \-> shared/geo/
                                        \-> shared/ui/
   ```
   - **FORBIDDEN:** importing from `state/` inside `shared/` (e.g. `mapStyles.ts` depends on pure leaf types in `mapTypes.ts`, never on reactive stores).
   - **FORBIDDEN:** direct `fetch()` or `apiFetch()` calls inside `.svelte` components or `*.svelte.ts` stores — all HTTP transport lives in `features/<domain>/api/*Api.ts`.
   - **FORBIDDEN:** calling `*Api.ts` directly from `.svelte` components while bypassing the feature store/controller.
   - **FORBIDDEN:** mutual imports between unrelated features — extract shared domain types into `shared/` or keep cross-feature imports strictly one-way.
3. **Cycle prevention:**
   - **Router:** Page components never import `src/router.ts`. Instead, they import navigation helpers from `@/shared/navigation`, which `router.ts` registers at startup alongside lazy page imports.
   - **WASM Worker:** Shared message and buffer contracts (`WorkerRequest`, `WorkerResponse`, `InlayPreviewData`, `MultiColorInlayPreviewData`) live in leaf module `engine/workerTypes.ts`, imported one-way by both `wasm.ts` and `worker.ts`.
   - **DOM safety:** Build MapLibre popup content with DOM APIs (`document.createElement` + `textContent` via `setDOMContent(...)`), never `.setHTML(...)`.

---

## 3. File Size Budgets & Decomposition Patterns

- **Size budget:** target **≤ 250–300 LOC** per `.svelte` / `.ts` file (hard limit **350 LOC** for all production files in `apps/web/src/`).
- **Page decomposition (e.g. `StudioPage.svelte`):**
  1. Reactive state, undo/redo history, autosave, terrain fetching, and export prompts live in focused `state/*.svelte.ts` modules.
  2. Pure rules (labels/markers, keybindings, snapshot normalization, math) live in `model/*.ts`.
  3. The page component remains a thin layout coordinator wiring child components together.
- **Store decomposition (e.g. `routes.svelte.ts`):**
  - Split cohesive responsibilities into dedicated stores (`routeEditor.svelte.ts`, `routeCollection.svelte.ts`, `routeProfile.svelte.ts`, `routeSegmentFetcher.ts`, `routePersistence.ts`, `routeGpx.ts`) behind a thin facade.
  - Keep STL/3MF/ZIP exports and `studio_config` persistence strictly inside `features/studio/`.
- **Tabs & modals:**
  - Each inspector tab (`ShapeControlsTab`, `InlayControlsTab`, `LabelControlsTab`, `ColorsControlsTab`) and each non-trivial modal is its own small `.svelte` component.
  - Deduplicate add/edit forms into a single reusable modal (e.g. `ProviderFormModal.svelte`).
- **Three.js & MapLibre engines:**
  - Keep one Three.js overlay helper per file under `engine/overlays/` (`BuildPlateHelper`, `DimensionGuidesHelper`, `ClipPlaneGuideHelper`, `MeasurementOverlay3D`).
  - Keep camera control, mesh lifecycle, raycast/measurement interaction, and scene orchestration in separate modules.
  - Share MapLibre trail/PMTiles setup and tile request transformation from `shared/geo/trailsAsset.ts` across `MapView` and `StlCropMiniMap`.

---

## 4. TypeScript Hygiene (`apps/web`)

- `apps/web/tsconfig.app.json` enforces `"noUnusedLocals": true` and `"noUnusedParameters": true`.
- Keep starter template files removed (`Counter.svelte`, `svelte.svg`, `vite.svg`, `hero.png`).
- **Frontend tests:** live exclusively in separate `*.test.ts` / `*.spec.ts` files (never inline inside production modules).
