# Core infrastructure

Env parses flavor configuration before optional service initialization. Invalid booleans, timeouts, URLs and production mock mode fail explicitly. AppCapabilities describes auth/push/biometrics/database/media intent; only enabled integrations are registered. See [optional capabilities](optional-capabilities.md).

Result<T> is Success<T> or Failure<T> carrying AppException. BaseApi maps Dio and parse errors at the boundary. Domain repositories expose FutureResult. Presentation translates error codes to localized messages and gives retry/empty/loading behavior appropriate to the feature.

SessionManager holds token/status/current identity. AuthRepository owns the backend-specific login/restoration/logout policy. Password persistence has been removed. See [auth](authentication.md).

KeyValueStore wraps preferences for nonsecret settings; SecureStorage wraps native protected storage for tokens. The Drift `AppDatabase` is optional and app-owned: it lives in `lib/app/database/` and `composeDatabase` opens it in bootstrap when `ENABLE_DATABASE` is set. Features own their tables and DAOs. Core holds only `FreshnessPolicy`, `Cached`/`CachedPage`, the list cache hook on `PagedListController` and the session-end hooks (`SessionManager.addSessionEndHook`). See [local persistence](local-persistence.md#database-drift).

AppLogger wraps Talker. Network request/response/error bodies are disabled by default because any endpoint may contain credentials or personal data. Sensitive headers are hidden. Never put secrets into URL query strings or arbitrary log messages. `AppLogger` also redacts secrets from messages, context and errors before they reach Talker or any `LogTransport`; an error-monitoring transport plugs in behind `ENABLE_CRASH_REPORTING`. See [Error handling and logging](error-handling-and-logging.md).

Localization and ThemeMode providers persist preferences independently. Both are optional app-level UI choices, not requirements for every feature.
