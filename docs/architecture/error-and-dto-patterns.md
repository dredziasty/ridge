# Error Handling & DTO Mapping Patterns

This document defines the standard for typed domain error handling and explicit DTO mapping across all Ridge applications and crates (`apps/server`, `apps/web`, `crates/*`).

---

## 1. Domain Errors & Transport Isolation (Rust)

### Anti-Pattern (Forbidden)
```rust
// BAD: Service returns Axum-coupled ApiError or StatusCode
use axum::http::StatusCode;
use crate::error::ApiError;

pub async fn get_route(pool: &PgPool, id: Uuid) -> Result<SavedRoute, ApiError> { ... }

// BAD: Raw SQL error message leaked into HTTP 500 body
impl From<sqlx::Error> for ApiError {
    fn from(err: sqlx::Error) -> Self {
        Self(RidgeError::Db(err.to_string())) // leaks internal DB details to clients!
    }
}
```

### Standard Pattern
1. **Every domain defines its own typed error enum with `thiserror`** (zero `axum::*`, `StatusCode`, or `HeaderMap` imports):

```rust
// src/routes/error.rs
use thiserror::Error;
use uuid::Uuid;

#[derive(Debug, Error)]
pub enum RouteError {
    #[error("Route {0} not found")]
    NotFound(Uuid),

    #[error("Access denied to route {0}")]
    Forbidden(Uuid),

    #[error("Invalid route geometry: {0}")]
    InvalidGeometry(String),

    #[error("Too many concurrent exports")]
    ExportLimitExceeded { retry_after_secs: u64 },

    #[error("Upstream elevation service unavailable")]
    ElevationUnavailable(#[source] Box<dyn std::error::Error + Send + Sync>),

    #[error("Database failure")]
    Storage(#[from] sqlx::Error),
}
```

2. **Only the HTTP layer (`handler.rs` or `error.rs` / `http/error.rs`) maps domain errors to HTTP responses:**

```rust
#[derive(serde::Serialize)]
pub struct ErrorDto {
    pub code: &'static str,
    pub message: String,
}

impl From<RouteError> for ApiError {
    fn from(err: RouteError) -> Self {
        match err {
            RouteError::NotFound(_) => Self::new(StatusCode::NOT_FOUND, "route_not_found", "Route not found"),
            RouteError::Forbidden(_) => Self::new(StatusCode::FORBIDDEN, "forbidden", "Access denied"),
            RouteError::InvalidGeometry(msg) => Self::new(StatusCode::BAD_REQUEST, "invalid_geometry", msg),
            RouteError::ExportLimitExceeded { retry_after_secs } => {
                Self::too_many_requests("export_limit", "Export queue busy", retry_after_secs)
            }
            RouteError::ElevationUnavailable(src) => {
                tracing::warn!(error = %src, "Elevation provider failed");
                Self::new(StatusCode::BAD_GATEWAY, "elevation_unavailable", "Elevation service unavailable")
            }
            RouteError::Storage(sql_err) => {
                // NEVER return sql_err.to_string() in the HTTP response body!
                tracing::error!(error = %sql_err, "Database error in routes");
                Self::new(StatusCode::INTERNAL_SERVER_ERROR, "internal_error", "Internal server error")
            }
        }
    }
}
```

3. **In `crates/*`:**
   - Never return `Result<_, String>` from public library APIs (`ridge-cache` uses `CacheError`; `ridge-core::routing` uses `RoutingError`).
   - Never call `.expect()` or `.unwrap()` on I/O or `RwLock` in production library code (`RoutingEngine::load` returns `Result<Self, RoutingError>`).
   - `ridge-stl::StlError` separates `InvalidInput(String)` from `Export(String)` (ZIP/3MF I/O failures).

---

## 2. Explicit DTOs & Explicit Mapping on Every Endpoint

### Mandatory Rules
1. **Every HTTP endpoint accepts and returns explicit types from `dto.rs`:**
   - No DB entity (`#[derive(FromRow)]`) may derive `Serialize` or leave a repository/service as an HTTP response.
   - No endpoint may directly return internal library/crate structs (`ridge_cache::CacheStats`, `ridge_core::routing::RouteOutput`, `ridge_stl::InlayOptions`, `crate::dem::DemSourceUsed`, or internal session structs).
   - No endpoint may accept or return raw `serde_json::Value` or inline `json!({ ... })` when the contract is known (including `/health`, `/auth/logout`, `PUT /routes/{id}/studio-config`, and error bodies).
2. **Mapping must be explicit (`From<Model> for Dto` or dedicated `to_*_dto` functions):**

```rust
// src/tiles/dto.rs
#[derive(serde::Serialize)]
pub struct TileCacheStatsDto {
    pub ram_entries: u64,
    pub ram_bytes: u64,
    pub disk_entries: u64,
    pub disk_bytes: u64,
    pub hits_ram: u64,
    pub hits_disk: u64,
    pub misses: u64,
}

impl From<ridge_cache::CacheStats> for TileCacheStatsDto {
    fn from(s: ridge_cache::CacheStats) -> Self {
        Self {
            ram_entries: s.ram_entries,
            ram_bytes: s.ram_bytes,
            disk_entries: s.disk_entries,
            disk_bytes: s.disk_bytes,
            hits_ram: s.hits_ram,
            hits_disk: s.hits_disk,
            misses: s.misses,
        }
    }
}
```

3. **Request DTOs live in `<feature>/dto.rs`** (never scattered inside `handler.rs`). Convert them via `TryFrom<RequestDto>` or an explicit validation/mapping function in the service before executing business logic.

---

## 3. Frontend Errors & DTO Mapping (`apps/web`)

1. **Single transport error type in `src/shared/api/apiClient.ts`:**
```ts
export class ApiError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = "ApiError";
  }
}
```
All API clients throw `ApiError` through the shared error response parser (`assertApiOk` / `apiJson`).
2. **Explicit DTO → frontend model mapping in `features/<domain>/api/`:**
   - Each API module defines `*Dto` interfaces matching the server JSON contract and explicit `map*FromDto(dto)` functions returning clean domain models from `features/<domain>/model/`.
   - Svelte components and stores operate on mapped frontend models rather than raw unvalidated server payloads.
3. **No `alert()` / `confirm()` / `prompt()` in stores:**
   - Stores expose explicit error state (`error: string | null`) or return operation results; UI components render banners, toasts, or modals.
