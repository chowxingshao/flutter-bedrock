# Authentication

Authentication is optional and disabled by default. ENABLE_AUTH=true with mock mode demonstrates sign-in from Settings, session restoration, logout and server-side write permissions. Items reads stay public.

| Email | Password | Permissions |
| --- | --- | --- |
| admin@example.com | demo1234 | items.read, items.write |
| viewer@example.com | demo1234 | items.read |

These are local fixtures, not real accounts. DemoAuthRepository uses BaseApi and SessionManager; it never persists passwords. Logout clears both tokens (access and refresh) and legacy remembered credentials. A real backend should also revoke the refresh token on logout; the demo backend does not. Invalid restored tokens clear the local identity. The mock transport owns enforcement, so hiding a button is not the authorization boundary.

Real remote auth requires implementing AuthRepository (and `SessionRefresher`) and replacing the repository in `composeAuth` (`lib/app/composition/auth_composition.dart`), which constructs `DemoAuthRepository`; bootstrap and the integration tests get the repository from there. Env deliberately rejects enabling remote auth until that integration is supplied.

## Session refresh

`SessionRefreshInterceptor` renews an expired access token on a 401 and replays the request once. It sits after `AuthInterceptor` and before `RetryInterceptor` and `ErrorInterceptor`.

- **One shared refresh.** Concurrent 401s wait for a single refresh call. The interceptor keeps a refresh counter (epoch) that increases after each successful refresh, and stamps every request with the value current when it is sent. A request stamped with an older epoch than the current one never refreshes again: it waits for any refresh in flight, then is replayed with the new token. A request whose 401 arrives while a refresh is running waits for it and is replayed after it succeeds.
- **One session at a time.** `SessionManager.generation` changes on every sign-in and sign-out. The interceptor stamps it on each request; a 401 from an earlier session passes through without a refresh, replay or expiry, so it is never replayed as the next user. The refresher captures the generation before its request and passes it to `updateTokens(generation:)`, which ignores tokens from an earlier session.
- **One replay.** A replayed request that is still unauthorised (401) expires the session. Uploads (`FormData`) are replayed with a clone; stream bodies are not replayed.
- **`SessionRefresher` contract.** The auth repository implements `SessionRefresher`, which exchanges the stored refresh token for new tokens. Its own requests must pass `BaseApi.skipAuth` and `BaseApi.skipRefresh`; otherwise a 401 from the refresh call would wait for itself (see [rule](rules/architecture.md)). Sign-in and sign-out pass `BaseApi.skipRefresh` too.
- **Transient and refused failures.** `isTransientFailure` decides, for both refresh and restore:

  | Failure | Outcome |
  | --- | --- |
  | Offline, connection dropped before a response, timeout, cancellation, 5xx/503, 408, 429 | Transient: the session is kept and the original request fails with the refresh error. |
  | Any other 4xx (the server answered), or an unrecognised failure | Refused: the session expires. |

  A refusal (the server rejects the refresh token) calls `SessionManager.expireSession`, which clears both tokens and the user. A refresher that throws something other than an `AppException` also expires the session, and only the error type is logged. If `expireSession` itself throws (storage failure), the request still completes with its error.
- **Offline cold start.** Opening the app offline with a stored token keeps the session. The user is loaded through `AuthRepository.loadCurrentUser()` when the connection returns or the app resumes. Until then Settings shows "Signed in. Your account details will load when you're back online."
- **Expired notice.** After expiry `lastSignOutReason` is `expired`. The router redirects to login from any page while it is, remembering the page in `?from=`; the login screen shows a localized "session expired" notice once and acknowledges it, and the user returns to the same page after signing in.
- **Known limitation.** A permission route opened before the user loads after an offline start (for example a deep link to an admin page) shows `/forbidden`, and stays there once the user loads; navigate again.
- **Dev actions.** With mocks enabled and a user signed in, the debug drawer's Actions tab has "Expire access token" and "Expire whole session" buttons to exercise both paths. They do not appear on a real backend.

To adopt your backend, implement `SessionRefresher` in your auth repository and register it in `composeAuth`. The demo token shape (2-minute access tokens, single-use refresh tokens valid for 7 days, `POST /auth/refresh`) is demo-only.

Test expired-token and concurrent-failure flows against your backend; the interceptor tests and `integration_test/` show both.

Recovery/OTP/reset workflows are deliberately omitted until your backend defines them. Biometrics should unlock an appropriate refresh/session credential, never replay a saved password. Configure platform permissions only after adopting that integration.
