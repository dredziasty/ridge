# Ridge Mobile (`apps/mobile`)

Flutter (Dart 3) alpine field companion for Ridge — Android-first MVP structured cleanly for future iOS builds. 3D Studio and the Admin Panel remain exclusively in `apps/web`.

## Prerequisites

- Flutter SDK (stable 3.x / Dart 3.x)
- JDK 17 and Android SDK (API 35+ / 36)
- Running local or self-hosted Ridge server (`apps/server`)

## Common Commands (from repository root)

```powershell
just dev mobile       # Run on connected Android device or emulator
just dev              # Start PostgreSQL and open terminals for server, web, and mobile
just check-mobile     # Format check + flutter analyze
just test-mobile      # Unit and widget tests
just verify-arch      # Strict monorepo architectural guardrails
```

### Local SSO Development over ADB

When testing against local Vite (`:5173`), Ridge server (`:3001`), and Bifrost OIDC (`:4000`):

```powershell
adb reverse tcp:5173 tcp:5173
adb reverse tcp:4000 tcp:4000
adb reverse tcp:3001 tcp:3001
```

Then enter `http://localhost:5173` on the login screen.

## Architecture & Product Docs

- [docs/architecture/mobile-patterns.md](../../docs/architecture/mobile-patterns.md) — feature-scoped architecture, layer DAG, pure `shared/ui/` rules, DTO boundaries, and testing guidelines.
- [PRODUCT.md](PRODUCT.md) — product direction, user persona, and visual identity (*The Alpine Instrument*).
