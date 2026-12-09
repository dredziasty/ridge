# Mobile Architecture Patterns (`apps/mobile`)

This document defines the feature-scoped layout, strict layer DAG, pure design system rules, DTO mapping contract, and testing conventions for the Flutter (Dart 3) mobile application in `apps/mobile`.

---

## 1. Scope & Platform Strategy

- **Target platform:** Android-first field companion (MVP), structured with clean platform abstractions (`lib/shared/platform/`) and an `ios/` runner skeleton so future iOS builds share the same domain and UI layers.
- **Explicit non-goals:** 3D Studio (`/studio/:id`) and the Admin Panel (`/admin`) remain exclusively in `apps/web`.
- **UI language:** Polish for all user-facing copy; all engineering documentation, code comments, tests, and commit messages stay strictly in English.
- **Versioning (`pubspec.yaml`):** Every PR changing production code, assets, dependencies, or native build files in `apps/mobile/` must bump `version` via `just bump-mobile <patch|minor|major|build>` (`versionCode` strictly increments by `+1` for Android upgrades and in-app self-update comparison).

---

## 2. Feature-Scoped Directory Layout (`apps/mobile/lib/`)

Code is organized by bounded feature domain rather than flat global buckets (`screens/`, `providers/`, `services/`):

```text
apps/mobile/lib/
├── main.dart                     # App bootstrap, edge-to-edge system chrome, ProviderScope
├── app/                          # App shell, GoRouter configuration, auth guard, theme persistence
│   ├── app.dart
│   ├── app_shell.dart
│   ├── router.dart
│   ├── splash_screen.dart
│   └── theme_mode_provider.dart
├── shared/
│   ├── ui/                       # 100% PURE Material 3 Design System (theme, logo, buttons, states, inputs)
│   ├── api/                      # ServerConfig, ApiError (sealed), ApiClient (Dio + Bearer + X-Ridge-Client-Id)
│   ├── platform/                 # SecureTokenStore (Keystore/Keychain), OIDC Custom Tab launcher, AppUpdaterPlatform
│   ├── db/                       # Offline SQLite/Drift database (Stage 2+)
│   └── geo/                      # Offline geo math, elevation, trail helpers (Stage 2+)
└── features/
    ├── auth/                     # api/, model/, state/, screens/, widgets/
    ├── map/                      # Map tab & vector trail layers (Stage 2+)
    ├── routes/                   # Routes list, details, offline packs (Stage 2+)
    ├── stats/                    # Activity statistics (Stage 5+)
    ├── updates/                  # Self-hosted APK update check, SHA-256 verification, native installer handoff
    └── profile/                  # Account overview, connection status, theme selector, update card, logout
```

---

## 3. Layer Boundary Rules (Enforced by `just verify-arch`)

1. **`shared/ui/` must remain 100% pure:**
   - May import only `dart:*`, `package:flutter/*`, and sibling files inside `lib/shared/ui/`.
   - **FORBIDDEN:** importing anything from `features/`, `shared/api/`, `shared/db/`, `shared/geo/`, `shared/platform/`, or `app/`.
2. **Strict dependency direction (DAG, zero circular imports):**
   ```text
   main.dart -> app/ -> features/*/screens/ -> features/*/state/ -> features/*/api/ -> shared/api/
                                            \-> features/*/widgets/ \-> features/*/model/ \-> shared/platform/
                                            \-> shared/ui/
   ```
   - **FORBIDDEN:** importing `package:dio/`, `package:http/`, `package:drift/`, `dart:io` `HttpClient`, `shared/api/api_client.dart`, or `shared/db/` inside any `screens/` or `widgets/` file. All network and database I/O goes through feature repositories/APIs orchestrated by Riverpod controllers in `features/*/state/`.
   - **FORBIDDEN:** circular Dart imports across any files in `apps/mobile/lib/`.
3. **File size budget:**
   - Aim for **<= 300 LOC** per production `.dart` file.
   - **Hard limit: 350 LOC** for all production `.dart` files under `apps/mobile/lib/` (excluding generated `*.g.dart` / `*.freezed.dart` and test files under `apps/mobile/test/`).

---

## 4. DTO Mapping & Error Handling

1. **Sealed transport error (`lib/shared/api/api_error.dart`):**
   - Map Dio transport failures and Ridge server `{ code, message }` error bodies into a typed sealed `ApiError` hierarchy (`NetworkApiError`, `UnauthorizedApiError`, `ForbiddenApiError`, `ClientApiError`, `ServerApiError`, `InvalidResponseApiError`).
   - Feature controllers translate `ApiError` into clear, actionable Polish copy for inline banners or snackbars — never expose raw Dio stack traces or server internal exceptions in the UI.
2. **Explicit DTO -> domain model mapping (`features/<domain>/model/` & `api/`):**
   - Every endpoint parses JSON into an explicit `*Dto` class and maps it via an explicit `toDomain()` method into immutable domain models.
   - Screens and widgets operate exclusively on mapped domain models, never raw `Map<String, dynamic>` payloads.
3. **Offline resilience:**
   - The auth guard validates sessions via `GET /auth/me`, clears credentials only on explicit `401 Unauthorized` / `403 Forbidden` (or logout), and falls back cleanly to the Keystore/Keychain cached `UserProfile` when offline so airplane mode in the mountains never locks a hiker out of the app.
   - Background self-update checks (`features/updates/`) run only when online (6-hour throttle) and silently swallow network errors; downloaded APKs are verified with streaming SHA-256 before invoking Android's `FileProvider` package installer.

---

## 5. Design System Standards ("The Alpine Instrument")

- **Two first-class Material 3 themes:**
  - **Alpine Slate (Dark):** Midnight Basalt (`#0D1014`), Slate Surface (`#151921`), Slate Charcoal (`#1E2430`), Chalk Mist (`#F3F5F8`), Alpine Trail Orange (`#F97316`).
  - **Daylight High-Contrast (Light):** Canvas (`#F7F8FA`), Surface (`#FFFFFF`), Ink (`#11161F`), High-Contrast Trail Orange (`#C2410C`, WCAG AA >= 5.1:1 for bright mountain sun).
- **Dynamic Color disabled:** Brand accents and PTTK/OSM trail colors never shift with device wallpaper hues.
- **Typography:** Bundled `Inter` for UI copy and `JetBrains Mono` with `FontFeature.tabularFigures()` for every numeric readout, URL/host code, distance, elevation, and timestamp.
- **Touch targets & ergonomics:** >= 48x48 dp for all interactive controls, 56 dp height for primary field CTAs, adaptive `NavigationBar` (< 600 dp) / `NavigationRail` (>= 600 dp), edge-to-edge `SafeArea`, and Android Predictive Back.

---

## 6. Testing & Verification

- **Separate tests only:** All unit and widget tests live under `apps/mobile/test/` mirroring `lib/` (`*_test.dart`). Never embed test helpers or test suites inside `apps/mobile/lib/`.
- **Required coverage per feature:**
  - Pure unit tests for crypto/PKCE, DTO mappers, API interceptors, URL normalization, and state/router redirect logic.
  - Widget tests covering Alpine Slate (dark), Daylight High-Contrast (light), and large accessibility text scaling (`textScaler: TextScaler.linear(1.3)`).
- **Commands:**
  - `just check-mobile` (`dart format --output=none --set-exit-if-changed` + `flutter analyze`)
  - `just test-mobile` (`flutter test`)
  - `just verify-arch`
