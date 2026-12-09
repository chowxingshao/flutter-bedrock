# Security

What the template does for you, what it leaves to you, and how to report a problem.

## Configuration and secrets

Configuration comes from `--dart-define` values read in `lib/core/config/env.dart` (`API_MODE`, `API_BASE_URL`, `CONNECT_TIMEOUT_MS`, `RECEIVE_TIMEOUT_MS`, `ENABLE_*` flags). Values compiled into an app can be extracted from the binary, so never put a secret there. Keep signing material in CI secrets ([CI secrets](ci-secrets/README.md)) and never commit it.

## Production rejects mocks

`Env` throws `Production cannot use mock transport.` when the prod flavor is configured with `API_MODE=mock`, so a release cannot ship the demo backend.

## Logging never carries secrets

- `AppLogger` passes every entry through `Redactor` (`lib/core/logging/redactor.dart`) before Talker or any crash transport sees it. `Redactor` removes keys, bearer tokens, JWTs and sensitive `key=value` pairs.
- The network logging interceptor (`buildLoggingInterceptor` in `lib/core/network/interceptors/logging_interceptor.dart`) hides `Authorization`, `Cookie`, `Set-Cookie` and `X-Api-Key`, and does not log request or response bodies.
- Keep secrets out of URLs and out of custom headers. The Dio logger writes straight to Talker, so it bypasses `Redactor`: it logs URLs as-is (including any query-string token), prints request headers other than those four, and stack traces are not redacted. Add any custom auth header name to `hiddenHeaders` in `buildLoggingInterceptor`. Logging is on by default in dev and staging and off in prod unless `ENABLE_LOGGING` is set.
- Crash reporting is off unless `ENABLE_CRASH_REPORTING` is set. See [error handling and logging](error-handling-and-logging.md).

## Credentials on the device

- The session token is stored with `flutter_secure_storage` (Keychain / Keystore) under `SecureStorageKeys.sessionToken` (key defined in `lib/core/storage/secure_storage.dart`, written by `lib/core/session/session_manager.dart`).
- Account passwords are never persisted. `SecureStorageKeys.savedPassword` exists only so old installs can delete it.

## Local database

The Drift database is on in dev and staging and off in prod and the example env (`ENABLE_DATABASE`). Every table is wiped when the session ends (sign-out or expiry). No encryption at rest is built in; see [local persistence](local-persistence.md#database-drift) for how to add it. Never cache secrets (tokens, passwords, payment data) in tables. Device backups: Android Auto Backup and iOS backups include the database file, while Keystore/Keychain tokens are not restored, so a restored device can start signed out with old cached rows. The template does not exclude the database from backup; apps with sensitive cached data should exclude it (Android `dataExtractionRules`/`fullBackupContent`, iOS excluded-from-backup file attribute), see [local persistence](local-persistence.md#database-drift).

## Navigation input

Deep links and `?from=` return paths are untrusted. `safeReturnPath` accepts only returnable internal paths, and every deep link passes the same route policy (`lib/app/router/route_policy.dart`) as in-app navigation ([deep links](deep-links.md)).

## Dependencies

Versions in `pubspec.yaml` and `tool/native_contract.json` are deliberate. Dependabot proposes updates, and an update lands only through a reviewed pull request.

## Debug drawer

Dev and staging builds carry a debug drawer; it is compiled out of prod and CI checks the prod binaries for it. It never shows token values. Its Services tab shows the privacy-screen mode and the pinning hosts, pin counts and last mismatches ([debug drawer](debug-drawer.md)).

## Privacy screen

`ENABLE_PRIVACY_SCREEN=true` (on in `.env.dev`, off elsewhere) hides app content in the app switcher, on every screen. Screenshots and screen recording keep working.

| Platform | Mode | How |
| --- | --- | --- |
| Android 13+ (API 33) | native | `setRecentsScreenshotEnabled(false)` in `MainActivity`: the stored Recents snapshot is blank. When Overview is opened straight from the app, the launcher can still show the app's live window in its card until the user leaves Overview; only `FLAG_SECURE` (which also blocks screenshots) hides that live tile. |
| iOS | native | `AppDelegate.swift` covers the window with the launch screen when the scene deactivates and removes it when it activates. The cover also shows behind Control Center, the notification shade and the Face ID prompt. |
| Android 7-12 (API 24-32) | overlay | `PrivacyOverlay` paints the surface colour over the app while it is inactive, hidden or paused. Best effort: Android may capture the Recents snapshot before that frame. |

Startup asks the platform once (`enablePrivacyScreen`, `lib/app/composition/security_composition.dart`); a failed call falls back to the overlay with a warning. With the flag off no channel call is made and the overlay is not in the tree. To also block screenshots, add `FLAG_SECURE` in `MainActivity` (a product decision; it also blocks screen recording and some accessibility tools).

## Certificate pinning

`ENABLE_CERT_PINNING=true` checks pinned hosts before any request bytes are sent. Off by default in every flavor.

**What is covered.** Every dart:io `HttpClient` in the main isolate: the main Dio, the reachability probe and `NetworkImage`. `PinningHttpOverrides` becomes `HttpOverrides.global` at startup; its connection factory opens the TLS socket, lets normal certificate validation run, then compares the SHA-256 hash of the leaf certificate's public key (SPKI) with the host's pins. Hosts not in `CERT_PINS` connect normally. **Not covered:** native SDKs (Firebase and other plugins do their own networking), WebViews, platform `URLSession`/`OkHttp` code, plain `http://` URLs, and background isolates: `HttpOverrides.global` is per isolate, so the notification-action handler (`notification_action_executor.dart`) and FCM background handlers are not pinned. A project that wires them up must install `PinningHttpOverrides` in that isolate (or not send tokens from it). While pinning is installed, every dart:io connection is direct (HTTP proxies are ignored, not only for pinned hosts) and a client's `badCertificateCallback` is not consulted.

**Configure.** In each `.env.<flavor>`:

```
ENABLE_CERT_PINNING=true
CERT_PINS=api.example.com:<current>,<backup>;cdn.example.com:<current>,<backup>
CERT_PINS_EXPIRE=2027-06-30
```

Hosts are matched exactly: no wildcards, ports or schemes. Each pin is the base64 SHA-256 of a public key. Get the current one from the live server:

```bash
openssl s_client -connect api.example.com:443 -servername api.example.com </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

or from a key file: `openssl pkey -in backup_key.pem -pubout -outform der | openssl dgst -sha256 -binary | openssl enc -base64`. Startup refuses fewer than 2 pins per host, a pin that is not a 32-byte base64 hash, a bad date, and (in remote mode) an `API_BASE_URL` host that is not pinned. Pins are hashes of public keys, not secrets: committing them is fine.

**Backup key.** Generate a second key pair now, keep its private key offline (not on the server), and ship its pin next to the current one. If the server key is lost or compromised, you can move to the backup key without waiting for an app update.

**Rotation.**

1. Generate the next key pair and add its pin to `CERT_PINS` (keep the current and backup pins).
2. Release, and wait until most installs have that build (the force-update gate, [app gates](app-gates.md), can require it).
3. Issue the server certificate on the new key and deploy it.
4. In a later release, remove the retired key's pin. Keep at least 2 pins at all times.

Reusing the same key on renewal (for example certbot `--reuse-key`) keeps the pin unchanged; most CAs and ACME clients make a new key by default, so check before renewing.

**Expiry.** From `CERT_PINS_EXPIRE` (00:00 Kuala Lumpur time) the app stops enforcing pins and logs a warning, so a build nobody updated is not locked out by a rotation it never saw. Set it to roughly the planned key lifetime plus a margin, and move it forward in each release. Empty means pins are enforced forever. Expiry is checked at startup.

**When a pin does not match.** The socket is closed before the request is written, so no token or body leaves the device. The request fails with `CertificatePinningException`; `AppErrorView` shows "Can't connect securely. If you're on public or work Wi-Fi, try another network." The request is not retried, the offline banner does not show (the probe counts it as reachable), and a token refresh that fails this way keeps the session. The mismatch is logged as an error with the host and the received hash (never the expected pins); with crash reporting on it is sent as a non-fatal. A bad pin in a release locks every install out of that host, so test pins against staging first, and always ship a backup pin. The force-update gate cannot rescue a bad-pin release: the version-policy check goes through the API host, which must be pinned, so recovery is `CERT_PINS_EXPIRE` plus users updating from the store.

## Not included

Certificate pinning and the privacy screen are opt-in (above). Screenshot blocking, root/jailbreak detection, a biometric app lock and WebView pinning are not included. Token refresh on 401 is built in (`SessionRefreshInterceptor`, see [authentication](authentication.md)); refresh tokens are stored in secure storage and never logged. Logout clears both tokens on the device; a real backend should also revoke the refresh token on logout (the demo backend does not).

## Reporting a vulnerability

Do not open a public issue. Use the repository's private vulnerability reporting (GitHub: Security → Report a vulnerability), or contact the maintainers privately.
