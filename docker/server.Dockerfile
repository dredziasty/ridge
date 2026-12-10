# Multi-stage production build for Ridge API server (+ sqlx CLI for migrations).
# Compatible with both classic `docker build` and BuildKit.
# Requires `data/trails.pmtiles` in the repository root.
ARG RUST_IMAGE=rust:1-bookworm
ARG RUNTIME_IMAGE=debian:bookworm-slim
ARG SQLX_CLI_VERSION=0.9.1

# Stage 1: Build sqlx-cli independently so it stays cached across app code edits.
FROM ${RUST_IMAGE} AS sqlx-builder

ARG SQLX_CLI_VERSION
RUN cargo install --locked sqlx-cli \
        --version "${SQLX_CLI_VERSION}" \
        --no-default-features \
        --features rustls,postgres

# Stage 2: Build ridge-server release binary.
FROM ${RUST_IMAGE} AS builder

WORKDIR /repo

# Cache workspace dependency compilation separately from source changes.
COPY Cargo.toml Cargo.lock ./
COPY apps/server/Cargo.toml apps/server/Cargo.toml
COPY crates/ridge-cache/Cargo.toml crates/ridge-cache/Cargo.toml
COPY crates/ridge-core/Cargo.toml crates/ridge-core/Cargo.toml
COPY crates/ridge-stl/Cargo.toml crates/ridge-stl/Cargo.toml
COPY crates/ridge-stl-wasm/Cargo.toml crates/ridge-stl-wasm/Cargo.toml
COPY crates/ridge-tools/Cargo.toml crates/ridge-tools/Cargo.toml

RUN mkdir -p \
        apps/server/src \
        crates/ridge-cache/src \
        crates/ridge-core/src \
        crates/ridge-stl/src \
        crates/ridge-stl-wasm/src \
        crates/ridge-tools/src \
    && printf 'fn main() {}\n' > apps/server/src/main.rs \
    && printf '' > crates/ridge-cache/src/lib.rs \
    && printf '' > crates/ridge-core/src/lib.rs \
    && printf '' > crates/ridge-stl/src/lib.rs \
    && printf '' > crates/ridge-stl-wasm/src/lib.rs \
    && printf '' > crates/ridge-tools/src/lib.rs \
    && cargo build --release --locked -p ridge-server \
    && rm -rf \
        apps/server/src \
        crates/ridge-cache/src \
        crates/ridge-core/src \
        crates/ridge-stl/src \
        crates/ridge-stl-wasm/src \
        crates/ridge-tools/src

# Build the real workspace sources.
COPY crates ./crates
COPY apps/server/src ./apps/server/src

RUN find apps/server/src crates -name '*.rs' -exec touch {} + \
    && cargo build --release --locked -p ridge-server \
    && strip target/release/ridge-server

# Stage 3: Minimal Debian runtime image.
FROM ${RUNTIME_IMAGE} AS runtime

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 ridge \
    && useradd --uid 1000 --gid 1000 --home-dir /app --shell /usr/sbin/nologin ridge \
    && mkdir -p /app/assets /app/data/photos /app/data/releases /app/migrations \
    && chown -R ridge:ridge /app

WORKDIR /app

COPY --from=builder /repo/target/release/ridge-server /usr/local/bin/ridge-server
COPY --from=sqlx-builder /usr/local/cargo/bin/sqlx /usr/local/bin/sqlx
COPY apps/server/migrations /app/migrations
COPY --chown=ridge:ridge data/trails.pmtiles /app/assets/trails.pmtiles

ENV RIDGE_BIND_ADDR=0.0.0.0:3001 \
    RIDGE_GRAPH_PATH=/app/data/poland-trails.bin \
    RIDGE_PHOTOS_DIR=/app/data/photos \
    RIDGE_RELEASES_DIR=/app/data/releases \
    RIDGE_LOG_FORMAT=json \
    RUST_LOG=info,sqlx=warn

USER ridge:ridge

EXPOSE 3001

HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=5 \
    CMD curl -fsS http://127.0.0.1:3001/health >/dev/null || exit 1

ENTRYPOINT ["/usr/local/bin/ridge-server"]
