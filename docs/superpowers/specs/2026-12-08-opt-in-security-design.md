# Opt-in security — design

Sub-project 6 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-08.

## Goal

Two protections ship in the template, each off by default behind its own `AppCapabilities` flag, and nothing initializes while a flag is off (`CLAUDE.md`):

1. **Privacy screen.** App content is hidden in the app switcher (Android Recents, the iOS app switcher). Screenshots and screen recording keep working.
2. **Certificate pinning.** Connections to pinned hosts are checked against the SHA-256 hashes of their leaf certificates' public keys (SPKI) before any request bytes are sent. A mismatch fails the request with a clear `CertificatePinningException`.

## Decisions

| Question | Decision |
| --- | --- |
| Privacy screen protects | The app-switcher snapshot only. No screenshot or screen-recording block (`FLAG_SECURE` is out of scope). |
| Privacy screen scope | App-wide: one flag, every screen. No per-route opt-in. |
| Privacy screen mechanism | Native first. Android 13+ (API 33): `Activity.setRecentsScreenshotEnabled(false)`. iOS: a native cover view added when the scene resigns active (`UIScene.willDeactivateNotification`), removed when it becomes active again. Android 24–32, or any channel failure: a Flutter overlay on inactive/hidden/paused, documented as best effort. |
| What to pin | Leaf SPKI SHA-256 hashes, base64 (OWASP style). Dart's TLS exposes only the leaf certificate, so intermediates and CAs cannot be pinned this way. At least 2 pins per host (current key + an offline backup key). |
| Pinning coverage | Every dart:io `HttpClient`, through `HttpOverrides.global`: the main Dio, the reachability probe and `NetworkImage`. Only listed hosts are checked; other hosts connect normally. Native SDKs (Firebase), WebViews and platform networking are not covered. |
| Where the check runs | `HttpClient.connectionFactory`: the factory opens the TLS socket, checks the leaf, and only then hands the socket to `HttpClient`. Dio's `validateCertificate` is rejected because it runs after the request (bearer token, body) has been sent. |
| Chain validation | Unchanged. System validation stays on; pinning is an extra check, never a replacement (`badCertificateCallback` is not set). |
| Pins per flavor | `CERT_PINS` in each `.env.<flavor>`. Pins are hashes of public keys, not secrets, so committing them is fine; the docs say so. |
| Pin expiry | Optional `CERT_PINS_EXPIRE=YYYY-MM-DD` (Kuala Lumpur date). From that date the override is not installed and a warning is logged, so a build that never updated is not bricked by a key rotation. Empty = enforce forever. Checked once at startup. |
| Pin mismatch | Socket destroyed before the request is written; mapped to a new `CertificatePinningException`; never retried; does not mark the app offline; does not end the session; logged as an error (host and received hash only). |
| Proxies | Pinned hosts always connect directly. An HTTP proxy is not supported for pinned hosts (Dart on mobile uses no system proxy by default). |
| Flags | `ENABLE_PRIVACY_SCREEN` (default `false`; `.env.dev` turns it on) and `ENABLE_CERT_PINNING` (default `false` in every flavor and in `.env.example`: the template has no real host to pin). |
| Dependencies | None added. `crypto` (already resolved, ^3.0.6) moves from `dev_dependencies` to `dependencies` for SHA-256. SPKI extraction is a small hand-written DER walker. |

## 1. Components

### Config (`lib/core/config/`)

- `AppCapabilities` gains `privacyScreen` and `certPinning`, each with a doc comment in the style of the existing flags ("Off: …").
- `Env` reads `ENABLE_PRIVACY_SCREEN`, `ENABLE_CERT_PINNING`, `CERT_PINS` and `CERT_PINS_EXPIRE`, and exposes `Env.certPins` (a `PinSet?`, `null` while pinning is off).
- `CERT_PINS` format: `host:pin,pin;host:pin,pin`, for example `api.example.com:47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=,Y9mvm0exBk1JoQ57f9Vm28jKo5lFm/woKcVxrYxu80o=`. Base64 never contains `:`, `,` or `;`. Whitespace around entries is trimmed. Hosts are matched exactly and case-insensitively (no wildcards).
- Validation, only while `ENABLE_CERT_PINNING=true`, each a `FormatException` with a message naming the key (same style as "Production cannot use mock transport."):
  - `CERT_PINS` is empty, or an entry has no `host:` part.
  - A host has fewer than 2 distinct pins.
  - A pin is not base64 or does not decode to 32 bytes.
  - `API_MODE=remote` and the `API_BASE_URL` host is not a pinned host.
  - `CERT_PINS_EXPIRE` is set and is not a valid `YYYY-MM-DD` date.
- While `ENABLE_CERT_PINNING=false`, `CERT_PINS` and `CERT_PINS_EXPIRE` are not parsed (a malformed value does not fail startup).

### Pinning (`lib/core/security/pinning/`)

- `pin_set.dart` — `PinSet(Map<String, Set<String>> pinsByHost, {DateTime? expiresOn})`: `pinsFor(host)`, `isExpired(DateTime now)` (true from the start of `expiresOn` in Kuala Lumpur time), and `PinSet.parse(String pins, String expire)` used by `Env`.
- `leaf_spki.dart` — `List<int> subjectPublicKeyInfo(List<int> certificateDer)` walks `Certificate → tbsCertificate`, skips the optional `[0]` version, serial, signature algorithm, issuer, validity and subject, and returns the full SubjectPublicKeyInfo TLV bytes; `String spkiSha256Base64(List<int> der)`. Malformed DER throws `FormatException` (treated as a mismatch by the caller).
- `certificate_pin_mismatch.dart` — `CertificatePinMismatch implements IOException` with `host` and `receivedPin`. `toString()` names the host and the received hash, never the expected pins.
- `pinning_http_overrides.dart` — `PinningHttpOverrides(PinSet pins, {SecurityContext? context})` extends `HttpOverrides`. `createHttpClient` calls `super.createHttpClient(context ?? this.context)` and sets `connectionFactory`:
  - Not `https`, or host not pinned: connect exactly as dart:io does without a factory (`Socket.startConnect` / `SecureSocket.startConnect` with the client's context).
  - Pinned host: `SecureSocket.startConnect(host, port, context: …)`; when the socket completes, hash `socket.peerCertificate`; on a match return the socket; otherwise `destroy()` it and fail the task with `CertificatePinMismatch`. A missing peer certificate is a mismatch.
  - The `context` parameter exists so tests can trust a local test certificate. Production passes none.
- **Spike (done before planning, passed):** `HttpClient` accepts an already-secured `SecureSocket` from `connectionFactory` for an `https` URI without a second handshake, and a failed task surfaces to Dio as a `DioException` (type `unknown`) whose `error` is the `CertificatePinMismatch`.

### Error mapping (`lib/core/error/`)

- `app_exception.dart` gains `final class CertificatePinningException extends AppException` (English message: "A secure connection to the server could not be verified."). `lib/` has no exhaustive switch over `AppException`, so the new subtype breaks nothing.
- `mapDioException` checks `e.error is CertificatePinMismatch` before its type switch and returns `CertificatePinningException`.
- `AppErrorView` shows the localized `errorInsecureConnection` text for it (the same way it handles `MaintenanceException`).
- `isTransientFailure` (`session_refresher.dart`) returns `true` for `CertificatePinningException`, so a refresh that fails on an intercepted network keeps the session.

### Network wiring (`lib/core/network/`)

- `RetryInterceptor`: never retries a pin mismatch. It already skips `DioExceptionType.unknown` (the type a mismatch arrives as); an explicit `error is CertificatePinMismatch` guard makes that independent of how Dio classifies the failure.
- `isConnectionFailure` (`reachability_interceptor.dart`) returns `false` for a pin mismatch (an explicit guard; the `unknown` type is already excluded), so `ReachabilityInterceptor` does not mark the app offline.
- `HttpReachabilityProbe.call` returns `true` when the failure's `error` is a `CertificatePinMismatch` (something answered on that host), so the banner does not claim the device is offline while screens show the security error. The probe gets the pinning automatically through `HttpOverrides.global` (closes sub-project 4's carry-forward note).

### Privacy screen (`lib/core/security/privacy_screen/`)

- `privacy_screen.dart` — `enum PrivacyScreenMode { off, native, overlay }`; `PrivacyScreen({MethodChannel? channel})` with `Future<PrivacyScreenMode> enable()`: invokes `enable` on `flutter_bedrock/privacy_screen`; `true` → `native`; `false`, `MissingPluginException` or `PlatformException` → `overlay` (the exception case logs a warning).
- `privacy_overlay.dart` — `PrivacyOverlay({required PrivacyScreenMode mode, required Widget child})`. In any mode but `overlay` it returns `child` unchanged and registers no listener. In `overlay` mode an `AppLifecycleListener` shows a full-screen cover on inactive, hidden and paused and removes it on resumed. The cover is a plain `colorScheme.surface` fill with no text or image, inside `ExcludeSemantics`. (`assets/logo` is not a bundled Flutter asset — it only feeds launcher-icon generation — so no logo is added to the bundle for this.) The covered app stays mounted (state kept).
- `privacyScreenModeProvider` (in `core/di/providers.dart`): the mode chosen at startup; `PrivacyScreenMode.off` while the flag is off.

### Native

- `android/.../MainActivity.kt` — overrides `configureFlutterEngine` and registers the `flutter_bedrock/privacy_screen` channel. `enable`: on API 33+ calls `setRecentsScreenshotEnabled(false)`, remembers it for the process (re-applied in `onCreate` if the activity is recreated) and returns `true`; below 33 returns `false`. Any other method → `notImplemented()`.
- `ios/Runner/AppDelegate.swift` — `didInitializeImplicitFlutterEngine` registers the same channel through the engine's plugin registry, handled by a small `PrivacyScreen` class in the same file (a new Swift file would need hand edits to `project.pbxproj`). `enable` starts observing `UIScene.willDeactivateNotification` and `UIScene.didActivateNotification` and returns `true`. On deactivate it adds a cover view (the `LaunchScreen` storyboard's initial view, falling back to a `systemBackground` view) over the scene's key window; on activate it removes it. `SceneDelegate.swift` is unchanged. The cover also appears over Control Center, the notification shade and the Face ID prompt; this is intended.

### Composition (`lib/app/`)

- `bootstrap.dart`:
  - Pinning on and not expired: set `HttpOverrides.global = PinningHttpOverrides(env.certPins!)` before `configureDependencies`, so every client built afterwards is pinned.
  - Pinning on and expired: log a warning naming the expiry date; install nothing.
  - Privacy screen on: `await PrivacyScreen().enable()` after binding initialization and before `runApp`; the mode overrides `privacyScreenModeProvider`.
  - Both off: no channel call, `HttpOverrides.global` untouched.
- `app.dart`: `MaterialApp.router`'s builder wraps its child in `PrivacyOverlay` (outermost, above `AppGate`).
- The integration `launch` follows the same path as bootstrap (as it does for product services).

## 2. Data flow

**Pinned request.** Dio → `IOHttpClientAdapter` → `HttpClient` (created by `PinningHttpOverrides`) → `connectionFactory` opens TLS, system chain validation passes, leaf SPKI hash checked → match: socket returned, request written; mismatch: socket destroyed, nothing written, `CertificatePinMismatch` → `DioException` → `ErrorInterceptor` → `CertificatePinningException` → the caller's `Result` failure → `AppErrorView` shows "Can't connect securely…".

**Privacy screen.** Bootstrap → `enable()` → mode stored → Android 13+/iOS: the OS uses the native protection, Flutter does nothing on lifecycle changes; Android 24–32: `PrivacyOverlay` covers on inactive/hidden/paused and uncovers on resumed.

## 3. Strings (en, ms, zh)

- `errorInsecureConnection` — en: "Can't connect securely. If you're on public or work Wi-Fi, try another network." ms and zh written to the same meaning.

The privacy cover has no text.

## 4. Edge cases

- A pin mismatch on the session-refresh call keeps the session (transient).
- A pinned host reached over plain `http` is not checked; production already requires an HTTPS `API_BASE_URL`, and the docs tell projects to use `https` for every pinned host.
- `NetworkImage` from a pinned host fails to load and shows the image's existing error placeholder; nothing else changes.
- Mock API mode with pinning on: the mock adapter makes no TLS connection, so API calls are not checked; images from a pinned host still are. Allowed, not an error.
- Expiry passes while the app runs: pinning keeps enforcing until the next launch.
- The privacy channel throws (no plugin, unexpected platform): `overlay` mode with a warning, never a startup failure.
- Biometric prompt on iOS triggers resign-active, so the native cover shows behind the system prompt.

## 5. Tests

### Unit

- `PinSet.parse` and every `Env` validation case in section 1, plus "flag off: junk `CERT_PINS` ignored".
- `PinSet.isExpired` around midnight Kuala Lumpur time.
- `leaf_spki`: RSA-2048 and EC P-256 test certificates in `test/fixtures/tls/` with expected hashes produced by `openssl` (the command is recorded in `test/fixtures/tls/README.md`); malformed DER throws `FormatException`.
- `mapDioException`: a `DioException` carrying `CertificatePinMismatch` → `CertificatePinningException`. `isTransientFailure` → `true`. `isConnectionFailure` → `false`.
- `PrivacyScreen.enable()` with a mocked channel: `true` → `native`; `false` → `overlay`; `MissingPluginException` → `overlay` with a warning.

### Behavior (real TLS, every OS)

A local `HttpServer.bindSecure` on `localhost` with the test certificate; `PinningHttpOverrides` gets a `SecurityContext` that trusts it.

- Matching pin: the request succeeds.
- Wrong pins: the request fails with `CertificatePinMismatch`, **and the server received zero requests**.
- Unpinned host: connects normally with the same override installed.
- Through `buildDio`: a mismatch reaches the caller as `CertificatePinningException`, is attempted once (no retry), and a `ReachabilityReporter` fake records no failure.
- `HttpReachabilityProbe` against the mismatching server returns `true`.
- Bootstrap composition: pinning off → `HttpOverrides.global` unchanged; pinning on with expired pins → unchanged plus a warning; pinning on → `PinningHttpOverrides` installed. Privacy off → no channel call and no `PrivacyOverlay` listener.
- `PrivacyOverlay` in `overlay` mode: covered after `inactive`, `hidden` and `paused`, uncovered after `resumed`, child state kept; in `native` and `off` mode nothing changes on lifecycle events.

### Cover colour

- A widget test asserts the cover fills the screen with `colorScheme.surface` in light and dark. No golden: a plain fill adds a Linux-only PNG without catching anything the assertion misses.

### Integration (emulator)

- An existing flow asserts that, with the dev flag on, the privacy mode on the API 35 emulator is `native`. The Recents thumbnail itself is not checked automatically.

### Not verified here (reported honestly)

- The iOS cover view runs only in CI's Build iOS job (compile plus `xcodebuild test`); its look in the app switcher needs a simulator or device on a Mac.
- Pinning against a real production host.

## 6. Docs

- `docs/security.md` (exists; replace its "There is no certificate pinning" line) gains sections on the privacy screen (a platform × mode table, the Android 24–32 caveat, the iOS Face ID note); pinning (what is and isn't covered, the `openssl` one-liner for an SPKI hash, the `CERT_PINS` format, why to keep a backup key pair offline, a step-by-step rotation: ship the backup pin → wait for adoption → rotate the server key → drop the old pin, how to choose `CERT_PINS_EXPIRE`, the failure behavior, "pins are public, not secrets", proxies unsupported, and that the force-update gate is the escape hatch for a bad pin release).
- Updated: `docs/optional-capabilities.md`, `docs/error-handling-and-logging.md` (the new exception and its retry/reachability/session behavior), `.env.example`, `README.md`, `docs/testing.md`, `CHANGELOG.md`, and the roadmap's status log and carry-forward notes.

## Out of scope

Screenshot and screen-recording blocking (`FLAG_SECURE`), per-screen privacy, CA trust-anchor pinning, root and jailbreak detection, a biometric app lock, WebView pinning, and pinning for native SDK traffic.

## Verification

`dart format`, `flutter analyze --fatal-infos --fatal-warnings`, `flutter test --no-pub`, `dart run tool/check_architecture.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_design_tokens.dart`, `flutter gen-l10n` drift check, the emulator integration suite with `--flavor dev`, and the CI checks on the PR (including Build iOS).

## Changes after approval (2026-12-08, before planning)

- `docs/security.md` already existed; it is extended, not created.
- iOS hooks in through `AppDelegate` and scene notifications instead of `SceneDelegate` overrides (no `project.pbxproj` edit, no override signatures that only CI can compile).
- The overlay golden became a colour assertion.
- The pinning spike ran before planning and passed: `HttpClient` accepts the already-secured socket from `connectionFactory`; a mismatch reaches Dio as `DioExceptionType.unknown` with `error` set to the mismatch and the server receives zero requests; the DER walker matches `openssl` for RSA and EC certificates. The override must build its client with `super.createHttpClient` (calling `HttpClient()` inside an override recurses).

## Done when

- Both protections have behavior tests while enabled and disabled, including "does not initialize while disabled".
- A pin mismatch maps to `CertificatePinningException`, is proven to send no request bytes, keeps the session and does not mark the app offline.
- `docs/security.md` documents rotation and failure behavior.
- The roadmap's status log and carry-forward notes are updated.
