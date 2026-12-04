# Token refresh — design

Sub-project 5 of the [React gap roadmap](../2026-12-01-react-gap-roadmap.md) (from its "Optional / later" list). Approved with the owner on 2026-12-04.

## Goal

Replace the documented 401-refresh extension point in `auth_interceptor.dart` with a built-in, backend-agnostic refresh flow:

1. A request that gets a 401 renews the session once and is replayed, invisibly to the caller.
2. Concurrent 401s share one refresh; a request sent before the latest refresh is replayed without refreshing again.
3. A refresh that fails for a transient reason keeps the session; a refused refresh expires it, and the user lands on login with a "session expired" notice and `?from=` to return.
4. Opening the app offline no longer signs the user out.
5. The demo backend, auth repository and OpenAPI contract implement short-lived access tokens with rotating refresh tokens as the working reference.

## Decisions

| Question | Decision |
| --- | --- |
| Token model | A core refresh hook plus a demo model: `SessionManager` holds an optional refresh token; the demo repository and mock backend implement access + rotating refresh tokens. Real apps replace the repository only. |
| Mechanism | Approach A: a separate `SessionRefreshInterceptor` in core and a `SessionRefresher` interface registered on a `SessionRefreshBridge` by the composition root (React Bedrock's `auth-bridge.ts` pattern). Not a `QueuedInterceptor`, not a package. |
| Proactive refresh | None. Refresh happens only on a 401. |
| Expiry UX | Session cleared, existing router redirect to `/login?from=<page>`, localized notice on the login screen. No notice after a manual sign-out. |
| Offline cold start | Keep the tokens; open signed in with `currentUser == null`; re-run `/auth/me` when connectivity returns. A refused refresh still expires. |
| OpenAPI | `openapi.yaml` gains `/auth/refresh` and `refreshToken` on `DemoSession`; `bedrock_api` is regenerated. **Precondition:** the owner upgrades local Flutter to 3.44.6 first, so `api_codegen --check` on CI matches the local output. |
| Delivery | Branch `feat/token-refresh`, PR to `main`. |

Out of scope: proactive/expiry-based refresh, refresh-token reuse detection beyond single-use rotation, cookie-based sessions, background-isolate token sharing, biometric re-auth on expiry, and the deferred minors from sub-project 4.

## 1. Components

### Core (`lib/core/`, backend-agnostic)

- **`core/session/session_refresher.dart` (new)**
  - `abstract interface class SessionRefresher { Future<void> refresh(); }` — renews the session or throws. Its own requests must be marked `skipAuth` and `skipRefresh`.
  - `class SessionRefreshBridge` — `VoidCallback register(SessionRefresher refresher)` (returns an unregister function that only removes that same refresher) and `SessionRefresher? get current`. Registered in GetIt beside `SessionManager`. The interceptor reads `current` at call time because `Dio` is built in `injector.dart` before the auth repository exists.
- **`core/network/interceptors/session_refresh_interceptor.dart` (new)** — section 2. Knows nothing about token shapes.
- **`SessionManager` (changed)**
  - `String? refreshToken`, persisted under `SecureStorageKeys.refreshToken` (`flutter_bedrock.refresh_token`), loaded by `restore()`.
  - `markAuthenticated({required sessionToken, String? refreshToken, CurrentUser? user})`.
  - `int generation` — identifies the session; incremented by `markAuthenticated` and by every sign-out/expiry. Work for a session (a refresh, a request) captures it first and compares it afterwards.
  - `updateTokens({required int generation, required String sessionToken, String? refreshToken})` — writes memory and secure storage; does not change `status` or `currentUser`; no-op unless `status == authenticated` and `generation` is still the current one (so a refresh that resolves after a sign-out, or after another account signs in, writes nothing). If the session changes while its writes are pending, the current session's tokens (or none) are written back.
  - `reload()` — re-reads both tokens (after resume); captures `generation` and the in-memory tokens first and assigns only if all are unchanged when the reads return, so a rotation that landed meanwhile is never undone.
  - `setCurrentUser(CurrentUser user)` — no token or status change; no-op unless authenticated.
  - `expireSession()` — clears like `signOut()` and sets `lastSignOutReason = SignOutReason.expired`; no-op unless authenticated (so concurrent failures expire once). Listeners are notified in a `finally`, so a failing storage delete still reaches the router.
  - `signOut()` clears both tokens and sets `lastSignOutReason = SignOutReason.user`.
  - `SignOutReason? lastSignOutReason`, cleared by `markAuthenticated`. Kept in memory only.
  - `sessionToken` keeps its name and remains the access token.
- **`AuthInterceptor` (changed)** — logic unchanged; the extension-point doc comment is replaced by a pointer to `SessionRefreshInterceptor`.
- **`buildDio` (changed)** — takes `SessionRefreshBridge`; chain `Auth → SessionRefresh → Retry → Error → Logging`; doc comment updated.
- **`BaseApi` (changed)** — `static Map<String, dynamic> get skipRefresh` → header `x-skip-refresh`, which the refresh interceptor consumes into the extra flag `bedrock.skipRefresh` (the same pattern as `skipAuth`), combinable as `{...BaseApi.skipAuth, ...BaseApi.skipRefresh}`.
- **`ErrorInterceptor` (changed)** — keeps an `AppException` already attached to the `DioException` instead of re-mapping it, so a 401 whose refresh failed offline reaches the caller as `NetworkException`.
- **`authStatusProvider` (new, `core/session/`)** — exposes `SessionManager.status` to widgets. "Signed in" is decided from it, never from `currentUser != null`.

### Auth feature (`lib/features/auth/`)

- **`AuthRepository` (changed)** — gains `FutureResult<CurrentUser> loadCurrentUser()` (GET `/auth/me`, then `setCurrentUser`), used by `restore()` and the reconnect loader.
- **`DemoAuthRepository` (changed)** — also `implements SessionRefresher`.
  - `signIn` stores `token` and `refreshToken` via `markAuthenticated`.
  - `refresh()` — captures `session.generation`, then POST `/auth/refresh` `{refreshToken}` with `skipAuth` + `skipRefresh`; success → `updateTokens(generation: <captured>, ...)`; failure → throws the `AppException`; no stored refresh token → throws `UnauthorizedException`.
  - `restore()` — section 3.
  - `signIn()` — POST `/auth/login` with `skipAuth` + `skipRefresh`.
  - `signOut()` — POST `/auth/logout` with `skipRefresh`, then `session.signOut()` whatever the result.
- **Reconnect user loader (new, `features/auth/data/`)** — a provider that, while auth is enabled, listens to `onlineStatusProvider` and the app lifecycle; on an offline→online transition or an `AppLifecycleState.resumed`, with `status == authenticated` and `currentUser == null` and no load already running, calls `/auth/me` once and `setCurrentUser` on success. (Resume covers a cold start that was online but got a 5xx, which never sees an offline→online transition.) Watched from the app root (`App.build`) only when auth is enabled.
- **Login screen** — in `initState` reads `lastSignOutReason`; on `expired` shows a localized notice (`AppBanner` with a Dismiss action), then calls `acknowledgeSignOutReason()` so it shows once.
- **Router** — `bedrockRedirect` gains `sessionExpired`: while `lastSignOutReason == expired`, any page except `/login` redirects to `/login?from=<page>`. Route policies alone would not do it, because most pages are public, so an expiry on Home would otherwise leave the user where they were with no explanation. A manual sign-out keeps today's behaviour (only protected pages redirect).
- **Settings** — the sign-in/sign-out button follows `authStatusProvider`; while signed in with an unknown user it shows "Signed in. Your account details will load when you're back online."; it reads `authEnabledProvider` instead of `Env` directly.

### Composition

- New `lib/app/composition/auth_composition.dart`: `composeAuth({authEnabled, restoreSession, api, session, bridge})` constructs `DemoAuthRepository`, registers it on the bridge, then restores (when `restoreSession`). With auth disabled it returns `null` and nothing is constructed or registered, so a 401 passes through as today.
- `lib/bootstrap.dart` calls it (restoring in mock mode, as today) and passes the instance to `ProviderScope(overrides: [authRepositoryProvider.overrideWithValue(...)])`, so the app and the bridge share one repository without GetIt reaching into the feature. The integration test's launch helper uses the same function.
- In mock mode bootstrap registers the `MockBackend` instance in GetIt; `lib/demo/mock_backend_provider.dart` exposes it (or `null`) to the Settings dev actions.

### Demo backend (`lib/demo/mock_backend.dart`)

- Login returns `{token, refreshToken, user}`.
- Tokens are self-describing (`<account>.<a|r>.<issuedMillis>.<serial>`), so a session stored on the device survives an app restart although the backend lives in memory. Demo only.
- Access tokens expire 2 minutes after issue, measured on an injectable clock (tests pass their own).
- With `requireAuth`, a request presenting a dead access token gets 401 `SESSION_EXPIRED` on any route (a read with no token stays public); `/auth/logout` with a dead token gets 401.
- `POST /auth/refresh` with a valid, unused refresh token returns a new pair and invalidates the old refresh token; otherwise 401 `REFRESH_INVALID`.
- Refresh tokens expire after 7 days.
- Expired access token on any protected route → 401 `SESSION_EXPIRED`.
- Dev-only "Expire session now" action in Settings, visible only in mock mode, which expires the current access token (and, with a second option, the refresh token) in the mock backend.

### OpenAPI and generated client

- `openapi.yaml`: `/auth/refresh` (request `{refreshToken}`, response `DemoSession`), `refreshToken` on `DemoSession`.
- Regenerate `packages/bedrock_api` with `dart run tool/api_codegen.dart` on Flutter 3.44.6. `generated_api_provider.dart` already shares the app's `Dio`, so the generated client gets refresh with no extra wiring.

### Localization

New keys in `app_en.arb`, `app_ms.arb`, `app_zh.arb`: the expired-session notice, the Settings "details unavailable offline" text, and the two dev expire-action labels. Run `flutter gen-l10n`.

## 2. Data flow

**Request.** `Auth` attaches `Bearer <access>`. `SessionRefresh.onRequest` sets `extra['bedrock.refreshEpoch'] = epoch` and `extra['bedrock.sessionGeneration'] = session.generation` on every pass (including retries), so the stamps match the token actually sent.

**401 response.** `SessionRefresh.onError` passes the error on unchanged when the status is not 401, the request has `skipRefresh` or `skipAuth`, `bridge.current` is null, or the session is not authenticated. Otherwise:

0. `extra['bedrock.sessionGeneration']` differs from `session.generation` → the request belongs to an earlier session (sign-out, or sign-out and another sign-in, since): pass the 401 on unchanged; no refresh, replay or expiry.
1. `extra['bedrock.refreshRetried'] == true` → still unauthorised after refreshing: `expireSession()`, pass the 401 on.
2. Request epoch < current epoch → a refresh finished after this request was sent: go to step 4.
3. Await the refresh in flight for this generation, or start one → on success `epoch += 1` (only if the generation is unchanged); `_inFlight = null` when it settles. All 401s of the same session that arrive meanwhile await the same `Future`; a refresh started for an earlier session is not awaited. A failed refresh whose session has since ended expires nothing. The refresh is not tied to any request's `CancelToken`.
4. Before replaying:
   - the session is no longer authenticated, or its generation changed → pass the original 401 on;
   - the caller's `CancelToken` is cancelled → reject with `DioException.requestCancelled`;
   - `data is FormData` → replay with `data.clone()`;
   - `data is Stream` → not replayable: pass the original 401 on (session kept; the caller may retry).
5. Replay with `dio.fetch(options)` carrying `refreshRetried: true`. The replay re-enters the whole chain (new token attached, `Retry`/`Error`/logging apply once). Success → `handler.resolve`; `DioException` → `handler.reject(e)` without calling following interceptors, as `RetryInterceptor` does.

**Expiry.** `expireSession()` sets `lastSignOutReason = expired` and notifies listeners; the router's `refreshListenable` re-runs `bedrockRedirect`, whose `sessionExpired` rule sends the user to `/login?from=<current>` from any page; the login screen shows the notice and acknowledges it (so Back does not loop); signing in returns to `from` through `safeReturnPath`.

**Cold start.** `restore()` loads both tokens; `/auth/me` runs through the same chain, so an access token that expired while the app was closed is refreshed and replayed.

## 3. Error handling

### Refresh failure classification

`refresh()` throws an `AppException` (its request passes through `ErrorInterceptor`). "Refused" means the server answered with a 4xx other than 408/429; `isTransientFailure` (`core/session/session_refresher.dart`) decides, and `restore()` uses the same function.

| Refresh error | Outcome |
| --- | --- |
| `NetworkException`, `TimeoutException`, `CancelledException`, `ServerException`, `MaintenanceException`; an `UnknownException` caused by a `DioException` with no response (the connection dropped after connecting); any `AppException` caused by a `DioException` whose response is 408 or 429 | Keep the session. Waiting requests fail with the refresh error. Epoch unchanged; the next 401 refreshes again. |
| `UnauthorizedException`, `ForbiddenException`, `ValidationException`, `NotFoundException`, `ConflictException`, any other `UnknownException` (another 4xx, or an unrecognised failure such as an unparseable body: treated as an answer, so a broken refresh endpoint cannot keep the app retrying) | `expireSession()`. Waiting requests fail with their original 401. |
| Not an `AppException` (refresher bug) | `expireSession()`, logged at `error`. Waiting requests fail with their original 401. |

The interceptor shows no UI.

### Logging

Through `AppLogger` (which redacts): `debug` "retrying after refreshing the session" with method and query-less path; `warn` "session refresh failed" with the refresh error's type and code; `warn` "still unauthorised after refreshing". Never tokens, bodies or query strings.

### Restore

`DemoAuthRepository.restore()`:

- no stored access token → `Success(null)`;
- `/auth/me` succeeds (possibly after a transparent refresh) → `setCurrentUser`, `Success(user)`;
- refused (the interceptor already called `expireSession()`, or `/auth/me` returns a non-transient error) → ensure `expireSession()`, `Failure`;
- transient (classification above) → keep tokens and `authenticated` status, `currentUser` stays `null`, `Failure(error)`.

With `currentUser == null`, `RoleGate` shows nothing role-gated and route policy treats the user as having no permissions until the reconnect loader fills it in. Every reader of `currentUserProvider`/`currentUser` (`settings_screen.dart`, `role_gate.dart`, `app_router.dart`) is checked for a sensible null state. `settings_screen.dart` used `user == null` to mean "signed out"; it switches to `authStatusProvider` and shows the offline text instead.

## 4. Testing

Unit tests drive the real `buildDio` chain over a fake `HttpClientAdapter`, as `retry_interceptor_test.dart` and `auth_interceptor_test.dart` do.

- **`test/core/network/session_refresh_interceptor_test.dart` (new)**
  - three concurrent 401s → one refresh; all replayed with the new token and succeed;
  - a request stamped before a finished refresh is replayed without a second refresh;
  - a replay that is still 401 → `expireSession()` once, no second refresh;
  - `skipRefresh`, `skipAuth`, and no registered refresher → 401 unchanged, no refresh;
  - each transient refresh error → session kept, waiters fail with that error, the next 401 refreshes again;
  - each refusing error and a non-`AppException` throw → `expireSession()` once, waiters fail with their 401;
  - sign-out during an in-flight refresh → no replay, session not resurrected;
  - a waiter's `CancelToken` cancelled → cancellation error, other waiters still succeed;
  - `FormData` replayed via clone with parts intact; `Stream` body not replayed;
  - the replay is mapped and logged exactly once;
  - a refresh error containing a token-like string never reaches a `LogTransport`.
- **`test/core/session/session_manager_test.dart`** — refresh token loaded/cleared; `updateTokens` and `setCurrentUser` are no-ops when not authenticated; `lastSignOutReason` is `expired` only after `expireSession()` and `user` after `signOut()`; `expireSession()` twice notifies once.
- **`test/features/auth/auth_repository_test.dart`** (mock backend with an injected clock) — login stores both tokens; `refresh()` rotates and the old refresh token is refused; an expired access token at restore is refreshed transparently; a transient failure at restore keeps the session with `currentUser == null`; a refused refresh at restore expires; logout with an expired access token does not refresh.
- **Reconnect loader test** — offline restore, then online → `/auth/me` once, user filled; a 5xx restore, then app resume → `/auth/me` once; a further reconnect or resume after success makes no call; overlapping triggers start one load; nothing runs with auth disabled.
- **Widget tests** — login notice after expiry (shown once, dismissible), none after manual sign-out; Settings signed-in-without-user state at text scale 2; dev actions only on mocks.
- **Router tests** — `bedrockRedirect` with `sessionExpired`; an expiry on a public page (Home) lands on `/login?from=<page>` with the notice; a manual sign-out on a public page stays put.
- **`ErrorInterceptor` test** — an attached `AppException` is kept.
- **`test/core/network/generated_client_test.dart`** — a `BedrockApi` 401 is refreshed and replayed through the shared `Dio`.
- **Integration (`integration_test/`)** — with the dev action: expire the access token, keep using the app without seeing login; expire both tokens, see login with the notice. Needs a device or emulator; report honestly if unavailable.

## 5. Delivery and verification

### Order

1. Owner upgrades local Flutter to 3.44.6 (precondition for step 6; steps 2-5 may start earlier only if the owner says so).
2. `SessionManager` and storage keys.
3. Bridge and `SessionRefreshInterceptor`, `BaseApi.skipRefresh`, `buildDio`.
4. Mock backend, `DemoAuthRepository`, composition, reconnect loader.
5. Login notice, Settings null-user state, dev expire action, ARB keys.
6. OpenAPI spec and regeneration; generated-client test.
7. Docs: `docs/security.md` and `docs/error-handling-and-logging.md` refresh sections, a Convention rule in `docs/rules/architecture.md` ("auth endpoints and a `SessionRefresher`'s own requests pass `skipAuth` and `skipRefresh`", Incorrect/Correct, kept clean under `check_rulebook`), CHANGELOG (Kuala Lumpur date/time), roadmap status and carry-forward.

### Local verification

`dart format` on touched files, `dart analyze --fatal-infos --fatal-warnings`, `flutter test --no-pub`, `dart run tool/check_architecture.dart` (core must not import `features/auth`), `check_design_tokens`, `check_material_icons`, `check_native_config`, `check_rulebook`, `flutter gen-l10n`, `dart run tool/api_codegen.dart --check`.

### Done when

- A 401 is refreshed once and replayed for both `BaseApi` and the generated client; concurrent 401s share one refresh.
- A refused refresh lands on login with the localized notice and returns to the previous page after sign-in.
- Opening the app offline keeps the session and fills the user on reconnect.
- With auth disabled, no refresher is constructed or registered.
- CI is green on the PR, including the OpenAPI drift check.
