# Backend Architecture Patterns (`apps/server`)

This document defines the layered structure, domain boundaries, and engineering standards for Rust backend code in `apps/server`.

---

## 1. Feature-Scoped Structure (Canonical Module Layout)

Each domain context (`routes`, `places`, `presets`, `tiles`, `dem`, `routing`, `auth`, `admin`, `releases`, `demo`) lives in its own folder under `src/<feature>/`:

```text
src/<feature>/
├── mod.rs          # Router wiring + public module API (NEVER `pub mod repo;`)
├── handler.rs      # HTTP/Axum transport only: extraction, service delegation, DTO/error mapping
├── service.rs      # Business rules, orchestration, domain validation (or `service/` dir if >350 LOC)
├── repo.rs         # SQL/SQLx queries + internal `FromRow` entities only (or `repo/` dir)
├── entity.rs       # Optional separate DB entities (`FromRow`) and domain models when `repo.rs` grows
├── dto.rs          # Explicit HTTP contracts (Request/Response DTOs) + explicit `From`/mapper functions
└── error.rs        # Typed domain error enum (`thiserror`)
```

**When to split a module into submodules:**
- Whenever a production file approaches **300–350 LOC** (hard limit: **350 LOC** per file in `apps/*`, excluding unit test files).
- Split large domains along clear sub-domain boundaries, for example:
  - `apps/server/src/routes/{handler,service,repo,stl}/`
  - Keep E2E integration tests in `tests/` (never inline inside `src/main.rs`).

---

## 2. Layer Responsibilities

### A. Handler (`handler.rs`) — HTTP Transport Only
- Extracts HTTP inputs (`Path`, `Query`, `Json<RequestDto>`, headers, cookies, and auth extractors like `CurrentUser` / `AdminSession`).
- Calls **only** functions from its own `service` (never `repo` directly, never `sqlx::query*`).
- Maps service results (`Result<DomainModel, DomainError>`) to `(StatusCode, Json<ResponseDto>)` or `ApiError` via explicit DTO mappers.
- Repetitive transport concerns (CSRF origin checks, session authentication, `admin` role enforcement, security headers) must live in **Axum middleware or extractors**, never copy-pasted across handlers.

### B. Service (`service.rs`) — Pure Domain Logic & Orchestration
- **FORBIDDEN:**
  - `sqlx::query*` (zero raw SQL in services).
  - Importing transport types: `axum::*`, `StatusCode`, `HeaderMap`, `HeaderValue`, `IntoResponse`, `CookieJar`, `FromRequestParts`.
  - Returning HTTP-coupled `ApiError` — services return their own typed domain error enum (see [error-and-dto-patterns.md](./error-and-dto-patterns.md)).
  - Passing the full `AppState` (coupled to `axum::extract::FromRef`) into domain logic — pass narrow, explicit dependencies (pool/repo, config, client) or Axum-free context structs.
- **ALLOWED:**
  - Business rule validation, resource access checks (e.g. `RouteAccess`), and orchestrating calls to the feature's own `repo` and public service facades of other domains.
  - Controlling transaction boundaries across multiple repository operations within the same domain via dedicated transactional repository methods without leaking SQL into services.

### C. Repository (`repo.rs`) — Persistence & DB Entities Only
- `mod repo;` is **always private** to its domain (**NEVER** `pub mod repo;`).
- Every query returns an explicitly named `#[derive(sqlx::FromRow)]` entity (or a scalar for `EXISTS`/`COUNT`). **Raw tuples** such as `Vec<(String, String)>` or `(Uuid, DateTime<Utc>)` are forbidden.
- `FromRow` entities **NEVER** derive `Serialize` or `Deserialize` (except private JSONB column wrappers deserialized internally).
- **No business logic in repos:** repositories must not enforce authorization/role decisions (e.g. `RouteAccess::can_edit`), mutate tables owned by other domains (e.g. `UPDATE routes` inside `auth/repo.rs`), or hide business rules inside SQL wrappers.
- Group insert/update arguments exceeding 4 fields into a dedicated `*Params` struct instead of adding `#[allow(clippy::too_many_arguments)]`.

---

## 3. Domain Boundaries & Acyclicity

1. **One database table = one domain owner:**
   - `auth` owns `users`, `sessions`, `auth_tokens`.
   - `routes` owns `routes`, `route_shares`, `route_prints`, `route_studio_configs`, `route_stats_exclusions`.
   - `places` owns `places`, `place_aliases`, `user_recent_place_searches`.
   - `tiles` owns `basemap_providers`.
   - `presets` owns `studio_presets`.
   - `releases` owns `mobile_releases`, `mobile_release_artifacts` (with binary storage behind `storage::ReleaseStorage`).
   - `water_features` belongs to the geodata context (`dem`), not `routes/repo.rs`.
2. **Cross-domain communication goes exclusively through public service APIs (or lower-level shared modules), never through `repo`:**
   - `admin` revokes user sessions through `auth::service` rather than `auth::repo`.
   - `routes/stl` queries nearby places through `places::service` rather than running SQL against `places`.
   - Post-login orphan route claiming invokes `routes::service::claim_orphan_routes(...)` via an application hook rather than mutating `routes` from `auth/repo.rs`.
3. **Strict DAG (zero circular dependencies):**
   - When two modules A and B share concepts, extract shared contracts, types, or constants into a lower-level module C that both depend on one-way:
     - `dem` and `tiles` share a lower-level `TileFetcher` / DEM tile contract rather than importing each other cyclically.
     - `routes::stl::dem` and `routes::stl::water` share `LocalProjection` from `routes/stl/projection.rs`.
     - `state` composes the application at startup (`main.rs`), while feature services depend only on their narrow dependencies, never on `AppState`.

---

## 4. Utility Hygiene (`crypto.rs`, `db.rs`)

- **Cryptography (`crypto.rs`)** contains strictly cryptographic primitives (password hashing, PKCE, tokens, RSA/JWKS key operations, constant-time comparisons). HTTP headers, cookies, client IP extraction, and CSRF live in `http/` (`http/cookies.rs`, `http/middleware.rs`), and SSRF/URL validation lives in `net/`.
- **Database bootstrap (`db.rs`)** is responsible solely for creating the connection pool and running schema DDL/migrations. Domain seeding, JWKS key management, and periodic garbage collection belong to their respective domain services/repositories.

---

## 5. Test Separation (Zero Inline Tests)

- **Never place `#[cfg(test)] mod tests { ... }` blocks or `#[test]` / `#[tokio::test]` attributes inside production source files.**
- **Integration and E2E tests:** Always place in `apps/<app>/tests/*.rs`.
- **Unit tests requiring access to private module items:** Place in a separate sibling file (`<mod>_tests.rs` or `<feature>/tests.rs`) linked with a single-line module declaration:
  ```rust
  // Inside a production file (e.g., src/dem/blend.rs):
  #[cfg(test)]
  #[path = "blend_tests.rs"]
  mod tests;
  ```
  or for a module directory (`src/places/mod.rs` + `src/places/tests.rs`):
  ```rust
  #[cfg(test)]
  mod tests;
  ```
- Test files must not contain production code and are excluded from production file LOC budgets.
