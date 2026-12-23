# Workspace Crates & Boundary Rules (`crates/*`)

This document defines the responsibility of each Cargo workspace crate and its domain purity rules.

---

## 1. Crate Dependency Map (Strict DAG)

```text
apps/server ──┬──► ridge-core (pure domain models, trail graph + A*, map math)
              ├──► ridge-cache (two-tier RAM + redb tile cache)
              └──► ridge-stl (3D watertight geometry engine, feature = "threemf")

ridge-stl-wasm──► ridge-stl (feature = "threemf")
ridge-tools   ──► ridge-core (graph & map math only)
```

All `Cargo.toml` manifests in `crates/*` inherit `version.workspace = true` and `edition.workspace = true`.

**File size budget:** Hard limit of **450 LOC** per production `.rs` file in `crates/*`.

**Tests in `crates/*`:** Tests live exclusively in separate files (`src/tests.rs`, `src/<mod>_tests.rs` wired via `#[cfg(test)] #[path = "..."] mod tests;`, or `tests/*.rs`), never as inline `#[cfg(test)] mod tests { ... }` blocks inside production source files.

---

## 2. Per-Crate Rules

### `crates/ridge-core`
- **Belongs here:** Pure domain types (`TrailGraph`, `RoutingEngine`, `ElevationSample`, `TileCoord`), algorithms (A* routing, `haversine_m`, Web Mercator), and shared domain constants.
- **Forbidden in `ridge-core`:**
  - **HTTP layer DTOs** (`CreateProviderDto`, `UpdateProviderDto`, `ToggleProviderDto`, `CreateRoutePayload`, `RouteSummary`, `SavedRoute`, `CreateRoutePrintPayload`) — these belong to `apps/server`.
  - **Unused transport/DB errors** — submodules export focused domain errors (e.g. `RoutingError`) without forcing HTTP status codes, `Db`, `Unauthorized`, or `TooManyRequests` onto library consumers.
  - **God facades and internal cycles:** Keep `RoutingService` separate from the optional `TileHttpClient` (gated behind the `http-client` feature flag).
  - **Library panics:** `RoutingEngine::load` returns `Result<Self, RoutingError>` (never `.expect()`), and `RwLock` access never calls `.unwrap()`.
  - **Dead code:** Do not keep unused modules (such as removed starter camera math) outside active feature flags.

### `crates/ridge-cache`
- Public API returns typed `CacheError` (`Io`, `Storage`, `Codec`, `TaskJoin`) — never `Result<_, String>`.
- Log disk read failures with `tracing::warn!` rather than silently swallowing errors with `.ok().flatten()`.
- Keep concerns modularized across `singleflight.rs`, `flusher.rs`, and `tiered.rs` (with tests in `tiered_tests.rs`).

### `crates/ridge-stl` & `crates/ridge-stl-wasm`
- `StlError` distinguishes `InvalidInput(String)` from `Export(String)` (ZIP/3MF/I/O failures); infallible encoders keep clean contracts.
- Keep geometry configuration decoupled from UI/persistence fields (`studio_config`, `points_geo`, legacy flags).
- Keep large geometry pipelines modularized along SRP boundaries:
  - `text/{font,layout,extrude,mod}.rs`, with shared watertight box primitives in `mesh.rs`.
  - `inlay/{options,context,plaque,bottom_label,bottom,base,mod}.rs` (avoiding hub coupling between `mod.rs` and submodules).
  - Share bilinear grid sampling (`sample_bilinear_grid`) and geometry constants (`SQRT3_HALF`) from a single definition without duplication.
- `ridge-stl-wasm` stays a thin FFI wrapper with zero business logic (use macros/helpers for repetitive metadata getters).

### `crates/ridge-tools` *(SQL Exception)*
- **Allowed exception:** ETL binaries in `crates/ridge-tools` (`import-places`, `import-water`) **may** execute parameterized `sqlx` queries inside transactions directly.
- SRP and cleanliness rules still apply:
  - Keep CLI entrypoints in `src/bin/` thin and modularize ETL logic in `src/` (e.g. `places/{model,normalize,scoring,aliases,classify,dedup,db,mod,tests}.rs`).
  - Reuse shared math from `ridge-core` (e.g. `ridge_core::routing::haversine_m`) instead of duplicating formulas.
