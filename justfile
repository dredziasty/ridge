osm_dir := "data/osm"
poland_pbf := "data/poland-latest.osm.pbf"
slovakia_pbf := "data/osm/slovakia-latest.osm.pbf"
czechia_pbf := "data/osm/czech-republic-latest.osm.pbf"
border_pbf := "data/poland-border.osm.pbf"
mountains_pbf := "data/mountains-border.osm.pbf"
pbf := env("RIDGE_OSM_PBF", if path_exists("data/poland-border.osm.pbf") == "true" { "data/poland-border.osm.pbf" } else { "data/poland-latest.osm.pbf" })
trails_pbf := "data/poland-trails.osm.pbf"
graph_bin := env("RIDGE_GRAPH_PATH", "data/poland-trails.bin")
trails_geojsonl := "data/trails.geojsonl"
trails_pmtiles := "data/trails.pmtiles"
migrations_dir := "apps/server/migrations"
osmium := if os() == "windows" { "wsl -e osmium" } else { "osmium" }
tippecanoe := if os() == "windows" { "wsl -e tippecanoe" } else { "tippecanoe" }

[private]
default:
    @just --list

# Check all projects, or only server or web.
[group("dev")]
check app="all":
    @just {{quote("check-" + app)}}

# Clean build artifacts and caches for all projects, or only rust or web.
[group("dev")]
clean app="all":
    @just {{quote("clean-" + app)}}

# Run Rust tests for the workspace, or a single crate (e.g. `just test ridge-stl`).
[group("dev")]
test pkg="":
    cargo test {{ if pkg == "" { "--workspace" } else { "-p " + quote(pkg) } }} --all-features

# Verify architectural invariants across the monorepo (strict mode by default).
[group("dev")]
[windows]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
verify-arch *args="--strict":
    @python scripts/verify-architecture.py {{args}}

# Verify architectural invariants across the monorepo (strict mode by default).
[group("dev")]
[unix]
verify-arch *args="--strict":
    python3 scripts/verify-architecture.py {{args}}

# Build the ridge-stl WASM package for the web client.
[group("dev")]
build-wasm:
    wasm-pack build crates/ridge-stl-wasm --target web --release --out-dir ../../apps/web/src/lib/wasm/ridge-stl --out-name ridge_stl_wasm

# Run server or web in development mode with hot reload.
[group("dev")]
dev app:
    @just {{quote("dev-" + app)}}

# Run the release server or preview the production web build.
[group("dev")]
prod app:
    @just {{quote("prod-" + app)}}

[private]
check-all:
    @status=0; \
        cargo check --workspace || status=1; \
        just check-web || status=1; \
        exit "$status"

[private]
check-server:
    cargo check -p ridge-server

[private]
check-web: (web-run "check")

[private]
clean-all: clean-rust clean-web

[private]
clean-rust:
    cargo clean

[private]
clean-web:
    node -e "const fs = require('fs'); for (const p of ['apps/web/.svelte-check', 'apps/web/dist', 'apps/web/node_modules/.vite', 'apps/web/node_modules/.tmp']) fs.rmSync(p, { recursive: true, force: true });"

[private]
ensure-watchexec:
    @watchexec --version >/dev/null 2>&1 || { echo "watchexec is required for dev hot reload (install via: cargo install --locked watchexec-cli, brew install watchexec, or scoop install watchexec)" >&2; exit 1; }

[private]
dev-server: ensure-watchexec
    watchexec -r -e rs,toml -w apps/server/src -w apps/server/Cargo.toml -w crates/ridge-core -w crates/ridge-cache -w crates/ridge-stl -w Cargo.toml -- cargo run -p ridge-server

[private]
dev-web: (web-run "dev")

[private]
prod-server:
    cargo run --release -p ridge-server

[private]
prod-web: web-build (web-run "preview")

[private]
[windows]
[working-directory("apps/web")]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
web-run script:
    @echo off
    setlocal
    set "pnpm_package="
    for /f "usebackq delims=" %%P in (`node -p "require('./package.json').packageManager"`) do set "pnpm_package=%%P"
    if not defined pnpm_package exit /b 1
    call npx.cmd --yes "%pnpm_package%" run "{{script}}"
    exit /b %errorlevel%

[private]
[unix]
[working-directory("apps/web")]
web-run script:
    npx --yes "$(node -p 'require('./package.json').packageManager')" run "{{script}}"

[private]
alias server := prod-server

[private]
alias server-dev := dev-server

[private]
alias web := dev-web

[private]
alias web-check := check-web

[private]
web-build: (web-run "build")

# Start PostgreSQL.
[group("db")]
db-up:
    docker compose up -d postgres

# Stop the Compose stack.
[group("db")]
db-down:
    docker compose down

# Apply pending migrations.
[group("db")]
db-migrate:
    sqlx migrate run --source "{{migrations_dir}}"

# Revert the last migration.
[group("db")]
db-revert:
    sqlx migrate revert --source "{{migrations_dir}}"

# Show migration status.
[group("db")]
db-status:
    sqlx migrate info --source "{{migrations_dir}}"

# Create a reversible migration.
[group("db")]
db-new name:
    sqlx migrate add -r --source "{{migrations_dir}}" "{{name}}"

# Download or refresh Poland, Slovakia, and Czechia OSM PBF extracts from Geofabrik.
[group("data")]
download-osm:
    mkdir -p data "{{osm_dir}}"
    if [ -f "{{poland_pbf}}" ]; then curl -fSL -z "{{poland_pbf}}" -o "{{poland_pbf}}" "https://download.geofabrik.de/europe/poland-latest.osm.pbf"; else curl -fSL -o "{{poland_pbf}}" "https://download.geofabrik.de/europe/poland-latest.osm.pbf"; fi
    if [ -f "{{slovakia_pbf}}" ]; then curl -fSL -z "{{slovakia_pbf}}" -o "{{slovakia_pbf}}" "https://download.geofabrik.de/europe/slovakia-latest.osm.pbf"; else curl -fSL -o "{{slovakia_pbf}}" "https://download.geofabrik.de/europe/slovakia-latest.osm.pbf"; fi
    if [ -f "{{czechia_pbf}}" ]; then curl -fSL -z "{{czechia_pbf}}" -o "{{czechia_pbf}}" "https://download.geofabrik.de/europe/czech-republic-latest.osm.pbf"; else curl -fSL -o "{{czechia_pbf}}" "https://download.geofabrik.de/europe/czech-republic-latest.osm.pbf"; fi

[private]
ensure-osmium:
    @{{osmium}} --version >/dev/null 2>&1 || { echo "osmium-tool is required (install via apt/brew or inside WSL)" >&2; exit 1; }

[private]
ensure-border-inputs:
    @[ -f "{{poland_pbf}}" ] || { echo "Missing {{poland_pbf}} — run 'just download-osm' first" >&2; exit 1; }
    @[ -f "{{slovakia_pbf}}" ] || { echo "Missing {{slovakia_pbf}} — run 'just download-osm' first" >&2; exit 1; }
    @[ -f "{{czechia_pbf}}" ] || { echo "Missing {{czechia_pbf}} — run 'just download-osm' first" >&2; exit 1; }

# Merge full Poland with mountain border buffers from Slovakia (Tatras/Fatra/Poloniny) and Czechia (Krkonoše/Sudetes/Beskids).
[group("data")]
prepare-border-osm: ensure-osmium ensure-border-inputs
    mkdir -p "{{osm_dir}}"
    {{osmium}} extract --strategy=complete_ways -p scripts/osm/sk-mountains.poly "{{slovakia_pbf}}" -o "{{osm_dir}}/sk-border.osm.pbf" --overwrite
    {{osmium}} extract --strategy=complete_ways -p scripts/osm/cz-mountains.poly "{{czechia_pbf}}" -o "{{osm_dir}}/cz-border.osm.pbf" --overwrite
    {{osmium}} merge "{{poland_pbf}}" "{{osm_dir}}/sk-border.osm.pbf" "{{osm_dir}}/cz-border.osm.pbf" -o "{{border_pbf}}" --overwrite

# Build a compact mountains-only PBF covering southern Poland + SK/CZ border ranges (smaller routing graph).
[group("data")]
prepare-mountains-osm: ensure-osmium ensure-border-inputs
    mkdir -p "{{osm_dir}}"
    {{osmium}} extract --strategy=complete_ways -p scripts/osm/pl-mountains.poly "{{poland_pbf}}" -o "{{osm_dir}}/pl-mountains.osm.pbf" --overwrite
    {{osmium}} extract --strategy=complete_ways -p scripts/osm/sk-mountains.poly "{{slovakia_pbf}}" -o "{{osm_dir}}/sk-border.osm.pbf" --overwrite
    {{osmium}} extract --strategy=complete_ways -p scripts/osm/cz-mountains.poly "{{czechia_pbf}}" -o "{{osm_dir}}/cz-border.osm.pbf" --overwrite
    {{osmium}} merge "{{osm_dir}}/pl-mountains.osm.pbf" "{{osm_dir}}/sk-border.osm.pbf" "{{osm_dir}}/cz-border.osm.pbf" -o "{{mountains_pbf}}" --overwrite

# Filter hiking and foot route relations.
[group("data")]
filter-trails: ensure-osmium
    {{osmium}} tags-filter "{{pbf}}" r/route=hiking,foot -o "{{trails_pbf}}" --overwrite

# Build the routing graph from the active PBF.
[group("data")]
build-graph:
    cargo run --release -p ridge-tools --bin build-graph -- "{{pbf}}" "{{graph_bin}}"

# Export trail colors and offsets to GeoJSONL.
[group("data")]
export-trails:
    cargo run --release -p ridge-tools --bin export-trails -- "{{trails_pbf}}" "{{trails_geojsonl}}"

# Import water polygons and rivers from OSM PBF into PostGIS.
[group("data")]
import-water:
    cargo run --release -p ridge-tools --bin import-water -- "{{pbf}}"

# Import peaks, saddles, huts, and towns from OSM PBF into PostgreSQL for search.
[group("data")]
import-places:
    cargo run --release -p ridge-tools --bin import-places -- "{{pbf}}"

# Build PMTiles from the exported trails.
[group("data")]
build-pmtiles:
    mkdir -p "$(dirname "{{trails_pmtiles}}")"
    {{tippecanoe}} \
        -o "{{trails_pmtiles}}" \
        -l trails \
        -Z4 -z14 \
        --read-parallel \
        --drop-densest-as-needed \
        --extend-zooms-if-still-dropping \
        --force \
        "{{trails_geojsonl}}"

# Rebuild the routing graph and trail tiles from the active PBF.
[group("data")]
data-all: filter-trails build-graph export-trails build-pmtiles

# Run the entire OSM data pipeline including PostGIS water and places search imports.
[group("data")]
data-full: data-all import-water import-places