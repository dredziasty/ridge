# Architecture Decision Records (ADRs)

This directory stores lightweight Architecture Decision Records (MADR-style) explaining **why** non-obvious architectural, algorithmic, or cross-cutting trade-offs were chosen in Ridge.

## Conflict-Free Naming Convention

Do **not** use sequential numbering (`0001`, `0002`, ...) and do **not** maintain a manual table of contents in this file — both cause avoidable merge conflicts across parallel branches and PRs.

Instead, name every ADR file using its **UTC timestamp** (`YYYY-MM-DD-HHMM`, 24-hour clock, no colons so filenames stay Windows-safe) and a short kebab-case slug:

```text
docs/adr/YYYY-MM-DD-HHMM-<short-kebab-slug>.md
```

Example: `docs/adr/2026-12-07-1328-interactive-routing-and-dem-split.md`.

Using UTC minute precision preserves strict chronological ordering even when multiple decisions are recorded on the same day, without merge conflicts across parallel branches. The directory listing itself serves as the chronological index.

## When to Write an ADR

Write an ADR when a change involves a meaningful trade-off that future contributors or agents could otherwise misinterpret or accidentally undo, such as:
- Choosing one algorithm, data structure, or caching boundary over viable alternatives
- Introducing deliberate accuracy/latency or RAM/CPU trade-offs
- Changing cross-domain contracts, external service dependencies, or storage formats

Skip ADRs for routine bug fixes, UI tweaks, or mechanical refactors that follow existing architecture guides.

## Lifecycle & Immutability

- **Status values:** `Proposed`, `Accepted`, `Superseded by <filename>`
- Treat accepted ADRs as immutable history. If a decision changes later, write a new timestamped ADR and update only the old ADR's `Status` line to `Superseded by YYYY-MM-DD-HHMM-<new-slug>.md`.
- Keep all ADRs strictly in **English** (per `AGENTS.md` Rule 11).

## Template

```markdown
# <Concise Decision Title>

- **Status:** Accepted
- **Date:** YYYY-MM-DDTHH:MMZ
- **Related Issue:** #<id>
- **Scope:** `crates/...`, `apps/server/...`, `apps/web/...`

## Context & Evidence

Concrete problem statement and measured data (benchmarks, profiling, constraints).

## Decision

Exact architectural or algorithmic choices made.

## Considered Options

- **Option A (rejected):** Why it was not chosen.
- **Option B (rejected):** Why it was not chosen.

## Consequences

- **Benefits:** Quantified gains.
- **Trade-offs:** Known limitations or behavioral nuances accepted intentionally.
- **Revisit when:** Concrete triggers that warrant superseding this decision.
```
