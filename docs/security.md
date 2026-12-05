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

## Not included

There is no certificate pinning. Token refresh on 401 is built in (`SessionRefreshInterceptor`, see [authentication](authentication.md)); refresh tokens are stored in secure storage and never logged. Logout clears both tokens on the device; a real backend should also revoke the refresh token on logout (the demo backend does not). Add certificate pinning if your threat model needs it.

## Reporting a vulnerability

Do not open a public issue. Use the repository's private vulnerability reporting (GitHub: Security → Report a vulnerability), or contact the maintainers privately.
