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

## Self-Hosted Android Release Signing & Distribution

Ridge Mobile is distributed directly from your self-hosted Ridge server (`/app` for authenticated downloads, `/admin#mobile` for release management, and in-app SHA-256-verified self-updates on Android).

1. **Generate a release keystore once** (keep it outside git and back it up safely — losing the keystore prevents in-place Android updates):
   ```powershell
   just mobile-keygen
   ```
   Copy `apps/mobile/android/key.properties.example` to `apps/mobile/android/key.properties` (gitignored) and fill in your credentials, or export `RIDGE_KEYSTORE_PATH`, `RIDGE_KEYSTORE_PASSWORD`, `RIDGE_KEY_ALIAS`, and `RIDGE_KEY_PASSWORD`. Release builds fail closed if signing credentials are missing.

2. **Bump the mobile version** (mandatory in every PR touching production mobile code; always increments `versionCode` by `+1`):
   ```powershell
   just bump-mobile patch   # or: minor, major, build
   ```

3. **Build a signed release APK** (defaults to `arm64-v8a` for compact size and exact `pubspec.yaml` `versionCode`):
   ```powershell
   # Optional: bind and lock the APK to a single Ridge server URL (hides the server input on LoginScreen)
   $env:RIDGE_DEFAULT_SERVER_URL = "https://ridge.example.com"
   just build-mobile
   ```
   Artifacts (`ridge-v<versionName>+<versionCode>-<abi>.apk`, `.sha256`, and `release-manifest.json`) are written to `apps/mobile/build/releases/`.

4. **Publish the release** from your deployment pipeline / CLI (web admin sessions cannot upload APKs):
   ```powershell
   $env:RIDGE_RELEASE_UPLOAD_TOKEN = "<server-upload-token>"
   just publish-mobile https://ridge.example.com "Release notes summary"
   ```

## Architecture & Product Docs

- [docs/architecture/mobile-patterns.md](../../docs/architecture/mobile-patterns.md) — feature-scoped architecture, layer DAG, pure `shared/ui/` rules, DTO boundaries, and testing guidelines.
- [PRODUCT.md](PRODUCT.md) — product direction, user persona, and visual identity (*The Alpine Instrument*).
