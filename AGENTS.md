# AGENTS.md — Ridge Architecture & Engineering Rules

This file defines non-negotiable architectural, documentation, and workflow rules enforced across the entire Ridge monorepo (`apps/server`, `apps/web`, `apps/mobile`, `crates/*`). Before making changes, consult the relevant guide in the reference table below.

## Non-Negotiable Rules

1. **Small files & SRP:** Every file owns a single responsibility. Aim for **≤ 300 LOC** of production code (hard limit **350 LOC** in `apps/*`, **450 LOC** in `crates/*`). Never create monoliths (`mod.rs` combining handler + service + repo + DTO, or 1000-line components/stores).
2. **Zero SQL outside repositories:** In `apps/server`, `sqlx::query*` calls exist **exclusively** in `repo.rs` (or `repo/`). **Only exceptions:** ETL binaries in `crates/ridge-tools` and schema DDL/migrations.
3. **DB entities stay in repos, never in HTTP:** Every repository returns named `#[derive(sqlx::FromRow)]` structs (no raw tuples like `Vec<(String, String)>` and no business logic in repos). `FromRow` structs **NEVER** derive `Serialize` or leave the backend as HTTP responses.
4. **Explicit DTOs & explicit mapping:** Every HTTP endpoint accepts and returns explicit types from `<feature>/dto.rs`, mapped via explicit `From` implementations or mapper functions. Never return DB models, internal `crates/*` structs (`CacheStats`, `InlayOptions`, `RouteOutput`), or untyped `serde_json::Value` / `json!({})`.
5. **Domain errors & transport isolation:** Services return typed domain errors (`thiserror`) and **NEVER** import `axum::*`, `StatusCode`, `HeaderMap`, `IntoResponse`, or return `ApiError`. Only the HTTP/handler layer maps domain errors to HTTP responses and **NEVER** exposes raw `sqlx::Error` details in HTTP 500 bodies.
6. **Thin handlers:** Handlers only parse HTTP input, delegate to their own `service`, and map domain results/errors to HTTP responses. Auth and CSRF belong in middleware/extractors, never in duplicated boilerplate.
7. **Feature-scoped modules & bounded contexts:** Organize code by domain context, never into flat utility buckets. `mod repo;` is always private — cross-domain communication goes exclusively through public service APIs. One database table = one domain owner.
8. **Frontend (`apps/web`):** `shared/ui/` stays 100% pure (zero imports from features, stores, APIs, or router). `.svelte` components and `*.svelte.ts` stores never call `fetch` / `apiFetch` directly (all HTTP goes through `api/*Api.ts` with typed `ApiError` and explicit DTO→model mapping). Never call `alert()` / `confirm()` / `prompt()` inside stores.
9. **Zero circular dependencies:** The import graph must be a strict DAG across Rust and TypeScript/Svelte.
10. **Separate test files only (never inline):** Never place `#[cfg(test)] mod tests { ... }` blocks or `#[test]` / `#[tokio::test]` functions inside production files. Integration tests live in `tests/`, unit tests live in separate `*_tests.rs` / `tests.rs` files (wired via `#[cfg(test)] #[path = "..."] mod tests;` or `#[cfg(test)] mod tests;`), and frontend tests live in `*.test.ts` / `*.spec.ts`.
11. **English-only documentation:** Keep all engineering and agent documentation (`AGENTS.md`, `README.md`, `docs/**`, code comments, docstrings, Issues, PR descriptions, and commit messages) strictly in **English**. User-facing UI copy may use the product's UI language, but technical documentation must always be in English.
12. **Issue-driven implementation & self-documenting work:** Every concrete implementation must be tracked by an Issue (and every PR must link to its Issue) so the project and its decisions document themselves. Exploratory, read-only activities do not create Issues unless explicitly requested. See the **Issue & PR Workflow** section below.
13. **Mobile version bump on `apps/mobile` changes:** Every PR that modifies production code, assets, dependencies, or native Android/iOS build configuration under `apps/mobile/` **MUST** bump `version` (`versionName+versionCode`) in `apps/mobile/pubspec.yaml` using `just bump-mobile <patch|minor|major|build>` (`versionCode` always increments by `+1`; use `minor` for `feat`, `patch` for `fix`/`refactor`/`perf`/`chore`, `major` for breaking changes, `build` for packaging-only rebuilds). Documentation-only or test-only changes in `apps/mobile/` do not require a version bump.
14. **Safe shell escaping & UTF-8 bodies for GitHub CLI (`gh`) and git:** Never pass Markdown bodies containing backticks (`` ` ``), `$`, quotes, or non-ASCII characters inside double-quoted PowerShell strings (`"..."`) or expandable here-strings (`@" ... "@`) — PowerShell interprets backtick sequences (e.g., `` `a `` → BEL `\x07`, `` `n ``, `` `t ``, `` `r ``, `` `0 ``) and mangles inline code such as `` `api/...` ``. Always write Issue, PR, and review comment bodies to a UTF-8 file and pass `--body-file <path>` (or use a single-quoted literal here-string `@' ... '@` only when strictly ASCII/UTF-8 safe), and pass multi-line commit messages via `git commit -F <path>`.

## Issue & PR Workflow

All implementation work in Ridge must be self-documenting through Issues and Pull Requests:

- **When to create an Issue:**
  - Create an Issue **only when transitioning to concrete implementation**.
  - **Do NOT create Issues** for read-only or exploratory work — **code reviews, reading/exploring the codebase, planning, analysis, or research** — unless the user explicitly asks to create one.
- **Required Issue content (concrete, not narrative prose):**
  - **Concrete Change Plan:** List specific planned changes scoped by exact monorepo areas (`apps/server`, `apps/web`, `crates/*`), modules/files, endpoints, migrations, or DTO contracts — avoid vague high-level descriptions.
  - **Definition of Done (DoD):** Clear, verifiable completion criteria.
  - **Tests & Verification:** Document the unit/integration tests added or updated and the verification commands executed (e.g., `just check`, `just test`, `just verify-arch`).
- **Handling scope changes:**
  - If implementation expands beyond the original scope, **update the existing Issue** to record the additional work, rationale, and architectural/design decisions made.
  - **Prefer extending the existing Issue** over creating numerous fragmented or unnecessary extra Issues.
- **PR linkage:**
  - Every Pull Request **MUST** reference its corresponding Issue (e.g., `Closes #<id>` or `Refs #<id>`).
- **Formatting & escaping hygiene:**
  - Always pass `gh issue create/edit` and `gh pr create/edit/comment` bodies via `--body-file <utf8-file>` rather than inline PowerShell double-quoted strings (`"..."` / `@"..."@`) so backticks, `$`, and UTF-8 characters are preserved verbatim without control-character corruption.

## When to Read Which Guide

| When working on... | Read first |
|---|---|
| Rust modules in `apps/server` (new feature, repo, handler, service, domain boundaries, `crypto`/`db`) | [docs/architecture/backend-patterns.md](docs/architecture/backend-patterns.md) |
| New endpoints, API contract changes, domain error handling, or DTO mapping (backend and frontend) | [docs/architecture/error-and-dto-patterns.md](docs/architecture/error-and-dto-patterns.md) |
| Feature layout, components, stores, API clients, or 3D engine in `apps/web` | [docs/architecture/frontend-patterns.md](docs/architecture/frontend-patterns.md) |
| Flutter feature layout, pure `shared/ui`, DTOs, themes, or testing in `apps/mobile` | [docs/architecture/mobile-patterns.md](docs/architecture/mobile-patterns.md) |
| Shared workspace crates in `crates/*` (`ridge-core`, `ridge-cache`, `ridge-stl`, `ridge-stl-wasm`, `ridge-tools`) | [docs/architecture/crates-and-boundaries.md](docs/architecture/crates-and-boundaries.md) |
| Recording or revisiting major architectural, algorithmic, or cross-cutting trade-offs (conflict-free ADRs) | [docs/adr/README.md](docs/adr/README.md) |

## Mandatory Verification Before Finishing Work

After every change, run and ensure all checks pass with zero errors and zero violations:

```powershell
just check
just test
just verify-arch
```
