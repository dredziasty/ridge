# Multi-stage production build for Ridge Web frontend (WASM + Svelte/Vite + Nginx).
# Compatible with both classic `docker build` and BuildKit.
# Requires `data/trails.pmtiles` in the repository root.
ARG RUST_IMAGE=rust:1-bookworm
ARG NODE_IMAGE=node:22-bookworm-slim
ARG NGINX_IMAGE=nginx:stable-alpine-slim
ARG NGINX_CONF=docker/nginx.conf
ARG WASM_PACK_VERSION=0.15.1

# Stage 1: Compile ridge-stl-wasm into browser ES module + .wasm artifact.
FROM ${RUST_IMAGE} AS wasm-builder

ARG WASM_PACK_VERSION

RUN rustup target add wasm32-unknown-unknown \
    && cargo install --locked wasm-pack --version "${WASM_PACK_VERSION}"

WORKDIR /repo

COPY Cargo.toml Cargo.lock ./
COPY apps/server/Cargo.toml apps/server/Cargo.toml
COPY crates ./crates

# Workspace manifest references apps/server; stub its entrypoint for Cargo resolution.
RUN mkdir -p apps/server/src \
    && printf 'fn main() {}\n' > apps/server/src/main.rs \
    && wasm-pack build crates/ridge-stl-wasm \
        --target web \
        --release \
        --out-dir ../../apps/web/src/lib/wasm/ridge-stl \
        --out-name ridge_stl_wasm

# Stage 2: Build the Svelte 5 / Vite production bundle.
FROM ${NODE_IMAGE} AS web-builder

ARG VITE_ROUTING_API_URL=/api
ENV VITE_ROUTING_API_URL=${VITE_ROUTING_API_URL}

RUN npm install -g pnpm@12.25.1

WORKDIR /repo

COPY pnpm-workspace.yaml pnpm-lock.yaml ./
COPY apps/web/package.json apps/web/package.json

RUN pnpm install --frozen-lockfile

COPY apps/web ./apps/web
COPY --from=wasm-builder /repo/apps/web/src/lib/wasm/ridge-stl /repo/apps/web/src/lib/wasm/ridge-stl
COPY data/trails.pmtiles /repo/data/trails.pmtiles

RUN pnpm --filter @ridge/web build

# Stage 3: Serve SPA assets + reverse-proxy `/api/` to `ridge-server`.
FROM ${NGINX_IMAGE} AS runtime

ARG NGINX_CONF=docker/nginx.conf

# Apply Alpine security patches released after the latest upstream base image rebuild.
RUN apk upgrade --no-cache

COPY ${NGINX_CONF} /etc/nginx/conf.d/default.conf
COPY --from=web-builder /repo/apps/web/dist /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=15s --timeout=5s --start-period=5s --retries=3 \
    CMD wget -qO- http://127.0.0.1/healthz >/dev/null || exit 1
