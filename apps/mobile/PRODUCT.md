# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Stack

Flutter (Dart 3) with Material 3, Riverpod, GoRouter, Dio, and native Android 12+ SplashScreen API (Android-first MVP with `ios/` runner skeleton and platform abstractions for future iOS builds).

## Users

- **Primary users:** The self-hosted Ridge instance owner and their trusted circle of hiking companions who sign in via OIDC SSO to reference planned routes, inspect trail maps, navigate offline in the mountains, and review trips from their phone.
- **Role awareness:** Standard `user` and `admin` roles carry over from the self-hosted Ridge server, while administrative management stays exclusively on desktop/web (`apps/web`).

## Product Purpose

Ridge Mobile is the offline-first field companion to the self-hosted Ridge mountain archive. It brings a hiker's planned routes, topographic trail reference, elevation profiles, GPS tracking, and trip photos directly onto the trail — even in airplane mode with zero cellular signal — while keeping everything synchronized with their self-hosted Ridge server when back online.

Success means a hiker can pull their phone out on a sunlit ridge with cold hands or gloves, open the app cleanly with zero flash or forced re-login offline, read telemetry and trail context at a glance, and trust that every session stays securely bound to their own Ridge server.

## Positioning

Unlike commercial hiking apps tied to subscription clouds and social feeds, Ridge Mobile connects directly to a user's private self-hosted Ridge server via server-mediated OIDC PKCE SSO (zero client secrets in the app binary), pairs offline-first trail reliability with the same route records used by Ridge Web's 3D terrain keepsake studio, and strips out every distraction that does not serve mountain hiking.

## Operating Context

- **At home / trailhead (online):** Configure the self-hosted Ridge server URL, verify server reachability (`GET /health`), sign in via OIDC SSO in a secure system browser tab (`Chrome Custom Tabs` / `ASWebAuthenticationSession`), and sync routes and offline regions.
- **In the mountains (offline / harsh light):** High-glare bright sunlight or pre-dawn dark conditions, spotty or absent cellular coverage (airplane mode), one-handed operation, and occasional glove use. Cached sessions and local data must remain immediately usable without locking the user out.
- **Multi-device sync:** Real-time synchronization and remote session revocation (Admin or OIDC backchannel logout) with the self-hosted Ridge server via `Authorization: Bearer` sessions and `X-Ridge-Client-Id` self-echo suppression.

## Capabilities and Constraints

- **UI language:** Polish only across all user-facing UI copy (engineering documentation, comments, and tests stay strictly in English).
- **Explicit non-goals:** 3D Studio (`/studio/:id`) and the Admin Panel (`/admin`) remain exclusively in `apps/web` and must never be duplicated in `apps/mobile`.
- **Navigation shell:** 4 top-level destinations — `Mapa`, `Trasy`, `Statystyki`, `Profil` — using an adaptive Material 3 `NavigationBar` on phones and `NavigationRail` on tablets/foldables, edge-to-edge `SafeArea`, and system Predictive Back support.
- **Authentication constraint:** Self-hosted configurable server URL; OIDC SSO via server-mediated PKCE (`GET /auth/mobile/login` -> `ridge://auth/callback` -> `POST /auth/mobile/exchange`); Bearer token stored strictly in OS hardware-backed secure storage (Android Keystore / iOS Keychain).
- **Undecided:** Whether iOS distribution will use TestFlight/App Store or private enterprise/local builds once Android MVP stages complete.

## Brand Commitments

- **Name:** Ridge.
- **Creative lineage:** Inherits *"The Alpine Instrument"* identity from `apps/web/DESIGN.md` — disciplined, glare-free cartographic instrument chrome free of social-fitness clutter, neon gradients, or gamified badges.
- **Brand mark:** Geometric Ridge `R` monogram carved by a dark basalt mountain silhouette and Alpine Trail Orange blaze (`RidgeLogo` in `tile` and `mark` variants), never nested inside an orange-soft icon well.
- **Trail & brand color integrity:** Dynamic Color (Material You wallpaper tinting) is intentionally disabled so brand accents and PTTK/OSM trail colors retain unambiguous meaning.

## Evidence on Hand

- Live Ridge monorepo with `apps/server` (Rust/Axum API, OIDC SSO, mobile PKCE + Bearer endpoints, realtime `/ws`) and `apps/web` (Svelte 5 map workspace, stats dashboard, 3D Studio, and `apps/web/DESIGN.md`).
- **Absences (do not fabricate):** Private self-hosted tool with no app-store ratings, public user counts, pricing tiers, or marketing testimonials; never invent them.

## Product Principles

1. **Never strand a hiker offline:** Airplane mode or spotty ridge reception must never invalidate a cached session or block access to local screens.
2. **Legible in sun and pre-dawn dark:** Both Alpine Slate (Dark) and Daylight High-Contrast (Light) are first-class themes tuned for real outdoor lighting, never an afterthought invert.
3. **Glove-ready precision:** Generous touch targets, tabular monospace telemetry, and standard Material 3 / OS ergonomics over decorative custom chrome.
4. **Private by architecture:** Configurable self-hosted server URL, zero embedded IdP secrets, OS Keystore/Keychain credential storage, and immediate compliance with server-side session revocation.

## Accessibility & Inclusion

- WCAG AA contrast (>= 4.5:1 body text, >= 3:1 large text and UI boundaries) in both Alpine Slate (Dark) and Daylight High-Contrast (Light).
- Minimum 48x48 dp touch targets for all controls and 56 dp height for primary field actions, with clear spacing between adjacent controls.
- Full support for dynamic system font scaling (`textScaler` >= 1.3) without clipped labels or overflowing buttons, plus respect for system Reduce Motion / Disable Animations preferences.
