# Ridge

> **Turn the trails you've conquered into tangible mountain keepsakes.**

Ridge is a hiking route planner, GPX importer, and 3D-printable terrain magnet studio built to bring your favorite hikes off the screen and into the physical world — transforming real elevation data and GPS tracks into miniature sculpted reliefs for your fridge, desk, or wall.

**Workflow:** Plan a trail on the map or import a GPX track → save and organize your adventures → sculpt the 3D relief live in **3D Studio** → export watertight, support-free `.stl` or multicolor AMS `.3mf` files ready to print and keep.

## Monorepo Overview

| Path | Role |
|---|---|
| `apps/web` | Svelte 5 + TypeScript + Tailwind CSS v4 frontend (MapLibre map workspace, Three.js + WASM 3D Studio, Admin panel) |
| `apps/server` | Rust + Axum + SQLx + PostgreSQL/PostGIS backend API (routing, saved routes, DEM cutouts, STL/3MF export, tile proxy, OIDC client) |
| `crates/ridge-core` | Trail graph, A\* routing engine, and map geometry math |
| `crates/ridge-cache` | Two-tier tile cache (in-memory Moka + on-disk redb) |
| `crates/ridge-stl` | Watertight 2-manifold 3D terrain magnet & insert generator (`.stl` / `.3mf`) |
| `crates/ridge-stl-wasm` | WebAssembly bindings running `ridge-stl` in the browser 3D Studio |
| `crates/ridge-tools` | OSM data pipeline CLIs (routing graph, trail PMTiles, PostGIS water & places) |

## Prerequisites

- **Rust** (2024 edition) + **`wasm-pack`**
- **Docker** (PostgreSQL 18 + PostGIS via `compose.yaml`) + **`sqlx-cli`**
- **Node.js** + **pnpm** (`packageManager` pinned in `apps/web/package.json`)
- **`just`** + **`watchexec`** (for dev hot reload)
- *(Optional, for rebuilding OSM datasets)* **`osmium`** and **`tippecanoe`**

## Local Development

1. **Configure environment:**
   Copy `.env.example` to `.env` and adjust values if needed.

2. **Start database, run migrations, and build WASM:**
   ```powershell
   just db-up
   just db-migrate
   just build-wasm
   ```

3. **Run services (in separate terminals):**
   Ensure your OIDC Identity Provider (e.g., [Bifrost](https://github.com/dredziasty/bifrost)) is running and configured in `.env`, then start Ridge:
   ```powershell
   just dev server   # http://127.0.0.1:3001
   just dev web      # Vite dev server
   ```

4. **Generate map & routing datasets *(optional)*:**
   ```powershell
   just download-osm
   just prepare-border-osm
   just data-full
   ```
   Run `just --list` to see all available recipes.

## Checks & Tests

```powershell
just check         # Cargo workspace + web type/Svelte checks
just test          # Full Rust workspace test suite (--all-features)
just verify-arch   # Strict architectural invariant verification
```

Run tests for a single crate with `just test <crate>` (e.g., `just test ridge-stl`).

## Engineering Documentation

Architecture rules, module boundaries, DTO/error patterns, and the Issue/PR workflow are documented in [AGENTS.md](AGENTS.md) and [docs/architecture/](docs/architecture/). For public demo deployments and reverse-proxy hardening, see [docs/demo-deployment.md](docs/demo-deployment.md).
