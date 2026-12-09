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

# Check all projects, or only server, web, or mobile.
[group("dev")]
check app="all":
    @just {{quote("check-" + app)}}

# Clean build artifacts and caches for all projects, or only rust, web, or mobile.
[group("dev")]
clean app="all":
    @just {{quote("clean-" + app)}}

# Run tests for the Rust workspace (and mobile when omitted), a single crate, or `mobile`.
[group("dev")]
test pkg="":
    @if [ "{{pkg}}" = "mobile" ]; then \
        just test-mobile; \
    elif [ "{{pkg}}" = "" ]; then \
        status=0; \
        cargo test --workspace --all-features || status=1; \
        just test-mobile || status=1; \
        exit "$status"; \
    else \
        cargo test -p "{{pkg}}" --all-features; \
    fi

# Run Flutter unit and widget tests for apps/mobile.
[group("dev")]
[windows]
[working-directory("apps/mobile")]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
test-mobile:
    @call flutter.bat test

# Run Flutter unit and widget tests for apps/mobile.
[group("dev")]
[unix]
[working-directory("apps/mobile")]
test-mobile:
    flutter test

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

# Run all environments in separate terminals, or only server, web, or mobile.
[group("dev")]
dev app="all":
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
        just check-mobile || status=1; \
        exit "$status"

[private]
check-server:
    cargo check -p ridge-server

[private]
check-web: (web-run "check")

# Format-check and analyze the Flutter mobile app.
[group("dev")]
[windows]
[working-directory("apps/mobile")]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
check-mobile:
    @echo off
    call dart.bat format --output=none --set-exit-if-changed lib test
    if errorlevel 1 exit /b %errorlevel%
    call flutter.bat analyze
    if errorlevel 1 exit /b %errorlevel%

# Format-check and analyze the Flutter mobile app.
[group("dev")]
[unix]
[working-directory("apps/mobile")]
check-mobile:
    dart format --output=none --set-exit-if-changed lib test
    flutter analyze

[private]
clean-all: clean-rust clean-web clean-mobile

[private]
clean-rust:
    cargo clean

[private]
clean-web:
    node -e "const fs = require('fs'); for (const p of ['apps/web/.svelte-check', 'apps/web/dist', 'apps/web/node_modules/.vite', 'apps/web/node_modules/.tmp']) fs.rmSync(p, { recursive: true, force: true });"

[private]
[windows]
[working-directory("apps/mobile")]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
clean-mobile:
    @call flutter.bat clean

[private]
[unix]
[working-directory("apps/mobile")]
clean-mobile:
    flutter clean

[private]
ensure-watchexec:
    @watchexec --version >/dev/null 2>&1 || { echo "watchexec is required for dev hot reload (install via: cargo install --locked watchexec-cli, brew install watchexec, or scoop install watchexec)" >&2; exit 1; }

[private]
dev-server: ensure-watchexec
    watchexec -r -e rs,toml -w apps/server/src -w apps/server/Cargo.toml -w crates/ridge-core -w crates/ridge-cache -w crates/ridge-stl -w Cargo.toml -- cargo run -p ridge-server

[private]
dev-web: (web-run "dev")

# Run the Flutter mobile app in development mode.
[group("dev")]
[windows]
[working-directory("apps/mobile")]
[script("cmd.exe", "/D", "/C")]
[extension(".cmd")]
dev-mobile:
    @call flutter.bat run

# Run the Flutter mobile app in development mode.
[group("dev")]
[unix]
[working-directory("apps/mobile")]
dev-mobile:
    flutter run

# Start PostgreSQL and spawn terminals running server, web, and mobile in development mode.
[group("dev")]
[windows]
[script("powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File")]
[extension(".ps1")]
dev-all: db-up
    $ErrorActionPreference = 'Stop'
    $root = (Get-Location).Path
    $shell = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh.exe' } else { 'powershell.exe' }
    $services = @(
        @{ Title = 'Ridge: Server'; Command = 'just dev server' },
        @{ Title = 'Ridge: Web';    Command = 'just dev web' },
        @{ Title = 'Ridge: Mobile'; Command = 'just dev mobile' }
    )
    if (Get-Command wt.exe -ErrorAction SilentlyContinue) {
        $escapedRoot = ($root -replace '"', '\"') -replace '\\$', '\\'
        $tabs = foreach ($svc in $services) {
            "new-tab --title `"$($svc.Title)`" --suppressApplicationTitle -d `"$escapedRoot`" -- $shell -NoExit -Command `"$($svc.Command)`""
        }
        $wtArgs = '-w new ' + ($tabs -join ' ; ')
        Start-Process -FilePath 'wt.exe' -ArgumentList $wtArgs
    } else {
        foreach ($svc in $services) {
            $cmd = "`$Host.UI.RawUI.WindowTitle = '$($svc.Title)'; $($svc.Command)"
            Start-Process -FilePath $shell -WorkingDirectory $root -ArgumentList '-NoExit', '-Command', $cmd
        }
    }
    Write-Host 'Spawned development terminals for server, web, and mobile.'

# Start PostgreSQL and spawn terminals running server, web, and mobile in development mode.
[group("dev")]
[unix]
[script("bash")]
dev-all: db-up
    set -euo pipefail
    root="$(pwd)"
    spawn_cmd() {
        local title="$1"
        local cmd="$2"
        if [ "$(uname -s)" = "Darwin" ]; then
            osascript -e "tell application \"Terminal\" to do script \"cd $(printf '%q' "$root") && $cmd\""
        elif [ -n "${TMUX:-}" ]; then
            tmux new-window -n "$title" -c "$root" "$SHELL -ic '$cmd; exec $SHELL'"
        elif command -v kitty >/dev/null 2>&1; then
            kitty --detach --directory "$root" --title "$title" "$SHELL" -ic "$cmd; exec $SHELL"
        elif command -v alacritty >/dev/null 2>&1; then
            alacritty --working-directory "$root" --title "$title" -e "$SHELL" -ic "$cmd; exec $SHELL" >/dev/null 2>&1 &
        elif command -v gnome-terminal >/dev/null 2>&1; then
            gnome-terminal --working-directory="$root" --title="$title" -- "$SHELL" -ic "$cmd; exec $SHELL"
        elif command -v konsole >/dev/null 2>&1; then
            konsole --workdir "$root" -p "tabtitle=$title" -e "$SHELL" -ic "$cmd; exec $SHELL" >/dev/null 2>&1 &
        elif command -v x-terminal-emulator >/dev/null 2>&1; then
            x-terminal-emulator -T "$title" -e "$SHELL" -ic "cd $(printf '%q' "$root") && $cmd; exec $SHELL" >/dev/null 2>&1 &
        elif command -v xterm >/dev/null 2>&1; then
            xterm -T "$title" -e "$SHELL" -ic "cd $(printf '%q' "$root") && $cmd; exec $SHELL" >/dev/null 2>&1 &
        else
            echo "No supported terminal emulator found. Run 'just dev server', 'just dev web', and 'just dev mobile' in separate terminals." >&2
            exit 1
        fi
    }
    spawn_cmd "Ridge: Server" "just dev server"
    spawn_cmd "Ridge: Web" "just dev web"
    spawn_cmd "Ridge: Mobile" "just dev mobile"
    echo "Spawned development terminals for server, web, and mobile."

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

# Bump `apps/mobile/pubspec.yaml` version (`patch`, `minor`, `major`, or `build`; always increments `versionCode`).
[group("mobile")]
[windows]
bump-mobile level="patch":
    python scripts/bump-mobile-version.py "{{level}}"

# Bump `apps/mobile/pubspec.yaml` version (`patch`, `minor`, `major`, or `build`; always increments `versionCode`).
[group("mobile")]
[unix]
bump-mobile level="patch":
    python3 scripts/bump-mobile-version.py "{{level}}"

# Build a signed Android release APK (default ABI: arm64-v8a; set RIDGE_DEFAULT_SERVER_URL to lock the APK to a single server).
[group("mobile")]
[windows]
build-mobile abi="arm64-v8a":
    python scripts/build-mobile-release.py --abi "{{abi}}"

# Build a signed Android release APK (default ABI: arm64-v8a; set RIDGE_DEFAULT_SERVER_URL to lock the APK to a single server).
[group("mobile")]
[unix]
build-mobile abi="arm64-v8a":
    python3 scripts/build-mobile-release.py --abi "{{abi}}"

# Publish the last built Android APK to a self-hosted Ridge server (requires RIDGE_RELEASE_UPLOAD_TOKEN).
[group("mobile")]
[windows]
publish-mobile server changelog="":
    python scripts/publish-mobile-release.py --server "{{server}}" --changelog "{{changelog}}"

# Publish the last built Android APK to a self-hosted Ridge server (requires RIDGE_RELEASE_UPLOAD_TOKEN).
[group("mobile")]
[unix]
publish-mobile server changelog="":
    python3 scripts/publish-mobile-release.py --server "{{server}}" --changelog "{{changelog}}"

# Generate a new Android release signing keystore in apps/mobile/android/ridge-release.jks (run once; back it up safely).
[group("mobile")]
mobile-keygen:
    keytool -genkeypair -v -keystore apps/mobile/android/ridge-release.jks -storetype JKS -keyalg RSA -keysize 4096 -validity 10000 -alias ridge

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