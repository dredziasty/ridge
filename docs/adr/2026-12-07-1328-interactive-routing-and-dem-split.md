# Interactive Routing Performance and DEM Source Split

- **Status:** Accepted
- **Date:** 2026-12-07T13:28Z
- **Related Issue:** #17
- **Scope:** `crates/ridge-core/src/routing/`, `apps/server/src/dem/elevation.rs`, `apps/server/src/routing/service.rs`, `apps/web/src/features/routes/state/`

## Context & Evidence

Interactive route planning (`POST /route`) exhibited multi-second loader stalls even for short segments (3–12 km). Profiling against the production graph (`data/poland-trails.bin`, 606 MB: 21,574,283 nodes, 44,152,726 directed edges) and live upstream DEM services isolated three compounding bottlenecks:

1. **Disconnected graph fragments and unidirectional A\* scans (`crates/ridge-core`):**
   - `poland-trails.bin` contains **196,697 weak connected components** (19.69M nodes in the main network; 1.89M nodes outside it, including 1.16M nodes in `< 50`-node dead-end fragments).
   - Only **32,067 directed edges (0.07%)** are asymmetric (one-way trails).
   - Blind `snap_to_nearest` snapped one endpoint to an isolated fragment in **22% (17/76)** of random 3–12 km southern Poland pairs, causing unidirectional A\* (two SipHash `HashMap`s + per-edge trig `haversine_m`) to scan all 19.93M main-component nodes for **6.0–7.3 s** before returning `NoConnection`.
   - On connected routes incurring `NON_TRAIL_PENALTY = 6.0`, the `1x` distance heuristic degraded A\* up to **176 ms** (920k pops).
2. **Synchronous GUGiK NMT calls + 2–3× resampling inflation (`apps/server`):**
   - `POST /route` awaited `elevation::profile_for` synchronously before returning route geometry.
   - `elevation.rs` emitted `(seg_len / 25.0).ceil()` samples per OSM graph edge. Dense mountain switchbacks (8–12 m vertex spacing) produced 2–3.2× too many points (e.g., 1,712 pts instead of 664 for a 16.6 km route → 22 GUGiK batches across 6 sequential waves at `GUGIK_MAX_CONCURRENCY = 4`).
   - Live `services.gugik.gov.pl/nmt/` showed heavy backend jitter (**152 ms** fast vs **1,127–1,323 ms** slow per 80-point batch, 3,500 ms timeout) and ~0% cache hit rate because batch keys hash all 80 exact coordinates together.
3. **Sequential frontend segment fetches (`apps/web`):**
   - `fetchCombinedRoute` awaited uncached waypoint segments sequentially in a `for` loop when moving middle waypoints, reversing, or building out-and-back routes.

## Decision

1. **Exact directed Bidirectional A\* with consistent average potentials and compact `ReverseOverrides` (`crates/ridge-core`):**
   - Represent reverse adjacency as `asym_forward_edges` + `asym_incoming` (~1 MB RAM for the 0.07% one-way edges) rather than duplicating the full CSR graph.
   - Use a fixed-plane admissible Euclidean `QueryMetric` with consistent average potentials $\pi_f(u) = (h(u, t) - h(s, u)) / 2$, $\pi_b(u) = -\pi_f(u)$, stopping optimally at `top_f + top_b >= best.cost`, with a single combined state map using a fast `u32` hasher.
   - Keep `routing::types` as a leaf module to preserve a strict submodule DAG.
2. **Runtime weak connected component index and component-aware snapping (`snap_pair`):**
   - Compute weak component IDs and sizes during background `RoutingEngine::load` (~0.5 s).
   - Keep raw nearest snapping unchanged when both endpoints already share a component (preserving small-island routing); only on component mismatch, search for the closest shared component within snap radius (preferring components with `>= 50` nodes if both raw snaps hit tiny fragments), returning `NoConnection` in O(1) when none exists.
3. **Split DEM strategy between interactive planning and persistence (`apps/server`, `apps/web`):**
   - `POST /route` samples elevation via `DemSourceMode::Terrarium` (locally cached z13 tiles in `tile_cache.redb`, `< 20 ms`).
   - Saving or updating geometry of a planned route (`!isGpxTrack`) sends `elevation_profile: null` so the server computes and persists the authoritative **GUGiK NMT 1 m** profile (`DemSourceMode::Auto` with Terrarium fallback), and the editor hydrates the persisted profile immediately after creation. Imported GPX tracks preserve their embedded elevation profile.
4. **True arc-length resampling (`25 m`) and parallel frontend segment fetches:**
   - Resample polylines strictly by cumulative arc length (`SAMPLE_STEP_M = 25.0`), preserving exact start and end coordinates.
   - Fetch uncached waypoint segments concurrently via `Promise.all` in `routeSegmentFetcher.ts`.

## Considered Options

- **Contraction Hierarchies (CH) or full reverse CSR:**
  - *Rejected:* A full reverse CSR adds ~438 MB RAM solely for 0.07% asymmetric edges. CH requires changing the `.bin` format, rebuilding `build-graph`, and adding complex preprocessing — unnecessary when bidirectional A\* achieves 0.45 ms median / 2.19 ms p90 on the existing binary graph.
- **Standard bidirectional A\* stopping at `f >= best`:**
  - *Rejected:* Under `NON_TRAIL_PENALTY = 6.0`, both frontiers still expand close to the full unidirectional radius (~3× slower than consistent average potentials on penalized routes: 15.7 ms vs 4.1 ms, and 199 ms vs 65.9 ms worst case).
- **Filtering tiny components solely in `build-graph.rs` (ETL):**
  - *Rejected as sole fix:* Would require rebuilding `poland-trails.bin` immediately and would leave `RoutingEngine` vulnerable if future OSM extracts reintroduce disconnected fragments. Runtime indexing works immediately on existing graphs and provides defense-in-depth (ETL pruning can still be added later to reduce file size).
- **Synchronous GUGiK NMT in `POST /route` after fixing resampling:**
  - *Rejected:* Even with 2–3× fewer points, GUGiK upstream jitter (1.2–3.5 s per batch) would still randomly stall interactive waypoint clicks.
- **Two-phase planning (geometry-only `/route` + background GUGiK elevation endpoint):**
  - *Rejected:* Adds a new HTTP contract, intermediate loading states, and visible elevation chart reflows on every click, whereas local Terrarium tiles already deliver immediate elevation previews in `< 20 ms`.

## Consequences

- **Benefits (measured on `data/poland-trails.bin`):**
  - Disconnected `NoConnection` latency dropped from **6,000–7,260 ms → 0.01 ms**.
  - In-range southern Poland connection rate improved from **59/76 (78%) → 76/76 (100%)**.
  - Connected routing speedups: 0.45 ms median / 2.19 ms p90; `Krakow W -> E` 23.4 ms → 4.03 ms; `Kuźnice -> Rysy` 1.9 ms → 0.72 ms; worst-case 231 km detour 176.4 ms → 65.9 ms.
  - Interactive `POST /route` elevation latency dropped from **2–15+ s → < 20 ms** on warm cache, while GUGiK save/refresh point counts dropped 2–3×.
  - Background `RoutingEngine::load` increased slightly (~0.6 s → ~2.1 s once at startup, off the request path).
- **Trade-offs:**
  - During interactive drawing, the elevation preview has Terrarium resolution (~25–30 m), so ascent/descent values may adjust slightly to GUGiK NMT 1 m upon clicking Save.
  - Runtime component index adds ~86 MB RAM (`Vec<u32>` over 21.6M nodes) plus ~1 MB for `ReverseOverrides`.
- **Revisit when:**
  - Planning single segments spanning hundreds of kilometers (e.g., 300–500 km traverses where CH or transit-node routing becomes worthwhile).
  - Introducing dynamic per-request routing weights (which would affect `ReverseOverrides` or require weight-agnostic indexing).
  - Adding an offline local Polish NMT 1 m tile/raster store (which would eliminate GUGiK network jitter and remove the need for the Terrarium/GUGiK split).
