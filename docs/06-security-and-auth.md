# 06 · Security & Auth

This template ships the **session/guard machinery** and a generic role-gating
widget, fully wired and testable end-to-end with **zero backend** — plus
UI-only screens for the usual auth flow (login, forgot-password, OTP, reset
password). What it does **not** ship: an auth repository/data source, a real
sign-in network call, a token-refresh strategy, a `/me` endpoint, sign-up, or
any fixed set of role values. Those are exactly the points where a real
backend's contract would matter, so they're left as documented extension
points instead of guesses. See [Wiring your backend](#wiring-your-backend) at
the end.

## Components

| Piece | Role |
| --- | --- |
| [`SessionManager`](../lib/core/session/session_manager.dart) | Single source of truth for auth state + the opaque session token; drives router redirects |
| [`CurrentUser`](../lib/core/session/current_user.dart) | Minimal, backend-agnostic in-app user identity (`id`, `displayName`, optional `email`, open `roles` set) |
| [`CredentialStore`](../lib/core/session/credential_store.dart) | Remembered email/password for prefill + biometric quick re-login |
| [`SecureStorage`](../lib/core/storage/secure_storage.dart) | Encrypted persistence (platform keystore) for the session token and remembered credentials |
| [`BiometricService`](../lib/core/security/biometric_service.dart) | Thin wrapper over `local_auth` for fingerprint/Face ID |
| [`RoleGate`](../lib/shared/widgets/role_gate.dart) | Widget that shows/hides UI based on `CurrentUser.roles` |
| [`route_guards.dart`](../lib/app/router/route_guards.dart) | Redirects based on `SessionManager.status` (splash / login / shell) — **not** role |
| Auth screens (`features/auth/presentation/screens/`) | Login / forgot-password / OTP verification / reset-password — presentation only, no data/domain layer |

## Session lifecycle

`SessionManager` is a `ChangeNotifier` exposing:

```dart
enum AuthStatus { unknown, authenticated, unauthenticated }
```

- **`unknown`** — startup state, before `restore()` has run.
- **`authenticated`** / **`unauthenticated`** — resolved states.

Being a `Listenable`, it's wired directly as GoRouter's `refreshListenable`
(merged with `SplashGate` — see [Route guards](#route-guards) below), so
every state change re-runs the redirect logic automatically.

| Method | Effect |
| --- | --- |
| `restore()` | Reads the persisted session token at bootstrap; sets `status` to `authenticated` if a token exists, else `unauthenticated`. Notifies. |
| `markAuthenticated({required sessionToken, CurrentUser? user})` | Persists `sessionToken`, sets the in-memory `currentUser`, `status` → `authenticated`. Notifies. |
| `reload()` | Re-reads the persisted token into memory without changing `status` (for after the app resumes, in case something outside the widget tree changed it). |
| `signOut()` | Clears the token from `SecureStorage` and in-memory state, `status` → `unauthenticated`. Notifies. |

Two things worth calling out explicitly, because they differ from a typical
backend-backed app:

- **`sessionToken` is opaque and its shape is entirely yours.** `SessionManager`
  stores whatever string you pass to `markAuthenticated` — a bearer JWT, an
  opaque session id, anything. There is no refresh token, no expiry field, no
  rotation logic here; extend the class if your backend needs one (see
  [Token/refresh model](#token-refresh-model-extension-point)).
- **`currentUser` is in-memory only — it is not persisted, and nothing
  restores it on a cold start.** There's no `/me`-style endpoint in this
  template to hydrate it from. After `restore()` on a fresh launch with a
  saved token, `status` is `authenticated` but `currentUser` is `null` until
  something calls `markAuthenticated` again in that process. If your backend
  has a "who am I" endpoint, call it right after `restore()` resolves
  `authenticated` and feed the result back through `markAuthenticated` (or add
  a dedicated setter) to repopulate `currentUser` on cold start.

## `CurrentUser` and roles

```dart
class CurrentUser {
  const CurrentUser({
    required this.id,
    required this.displayName,
    this.email,
    this.roles = const {},
  });

  final String id;
  final String displayName;
  final String? email;
  final Set<String> roles;
}
```

`roles` is an **open `Set<String>`** — there is no fixed `Role` enum and no
assumed values (no `admin`/`hr`/`employee` or similar baked in). Define
whatever role strings your backend actually uses and populate them when you
map your backend's user payload into a `CurrentUser`.

`currentUserProvider` (in `current_user.dart`) is the read-only Riverpod
bridge from `SessionManager` (a plain `ChangeNotifier`, not itself part of the
Riverpod graph) — it watches the session and rebuilds whenever
`SessionManager` notifies:

```dart
final currentUserProvider = Provider<CurrentUser?>((ref) {
  final session = ref.watch(sessionManagerProvider);
  void listener() => ref.invalidateSelf();
  session.addListener(listener);
  ref.onDispose(() => session.removeListener(listener));
  return session.currentUser;
});
```

## `RoleGate`

[`role_gate.dart`](../lib/shared/widgets/role_gate.dart) lives in
`lib/shared/widgets` (not inside the `auth` feature) since it's a
general-purpose UI primitive any feature's presentation layer can reach for.
Two constructors:

```dart
// Arbitrary predicate over the whole CurrentUser (including a null user):
RoleGate.when(
  allow: (user) => user != null && user.roles.contains('admin'),
  child: const AdminOnlyButton(),
)

// Shorthand for "must have this one role":
RoleGate.role('admin', child: const AdminOnlyButton())
```

Both render `child` when `allow(user)` is true and `fallback` otherwise
(`SizedBox.shrink()` by default). Internally it just watches
`currentUserProvider` and evaluates the predicate — no special-casing of any
role value.

**This is a UX affordance, not a security boundary.** `RoleGate` and any
inline `roles.contains(...)` check only hide UI on a device that already has
a session — they say nothing about what the backend will actually allow. Your
backend must independently enforce the same policy server-side and reject a
hidden action if it's invoked anyway (e.g. a crafted request), typically by
returning `403` → `ForbiddenException` (see
[04 · Networking & API](04-networking-and-api.md#error-mapping-error_mapperdart)).
Hiding a route's entry point behind `RoleGate` is also not the same as
guarding the route itself — see [Route guards](#route-guards) below.

## Route guards

[`route_guards.dart`](../lib/app/router/route_guards.dart)'s `guardRedirect`
is driven purely by `SessionManager.status` plus `SplashGate` (holds the
splash route until its intro animation finishes, so a near-instant `restore()`
doesn't skip it) — it does **not** know about roles at all:

```dart
String? guardRedirect(
  SessionManager session,
  GoRouterState state, {
  required bool onboardingComplete,
  required bool splashComplete,
}) {
  final location = state.matchedLocation;
  if (location == Routes.splash && !splashComplete) return null;

  switch (session.status) {
    case AuthStatus.unknown:
      return location == Routes.splash ? null : Routes.splash;
    case AuthStatus.unauthenticated:
      if (location == Routes.splash) return Routes.login;
      return Routes.publicRoutes.contains(location) ? null : Routes.login;
    case AuthStatus.authenticated:
      const guarded = {Routes.splash, ...Routes.publicRoutes};
      return guarded.contains(location) ? Routes.home : null;
  }
}
```

- `unknown` → hold on the splash route while the session restores.
- `unauthenticated` → any route in `Routes.publicRoutes` (`login`,
  `forgot-password`, `otp-verification`, `reset-password`) is allowed;
  everything else redirects to `Routes.login`.
- `authenticated` → splash and every public route redirect to `Routes.home`;
  everything else proceeds.

`app_router.dart` wires this as `GoRouter.redirect`, with
`refreshListenable: Listenable.merge([session, splashGate])` so both signals
re-trigger it. The authenticated area is a `StatefulShellRoute` (the bottom-nav
tabs — `home`, `settings`); the `_template` example screen is pushed over it.
There is **no per-route role guard** in the router — a role-gated destination
(if you add one) relies entirely on its entry point being hidden by
`RoleGate` upstream; reaching the route directly still renders the screen,
and any backend call it makes then fails with whatever your backend returns
for an unauthorized action. If a screen needs to fail closed rather than just
have a hidden entry point, add the check inside that screen.

## Auth UI scaffolding

`features/auth/presentation/screens/` has four screens and **no `data/` or
`domain/` layer** — there is no auth repository, no DTOs, no sign-up screen.
Each screen's submit is a documented placeholder:

- **`login_screen.dart`** — the one screen that actually flips app state.
  `_authenticate()` is annotated `// TODO: call your backend`; today it
  simulates latency, saves the entered email/password to `CredentialStore`,
  and calls:

  ```dart
  await session.markAuthenticated(
    sessionToken: 'local-placeholder-token',
    user: CurrentUser(id: email, displayName: email, email: email),
  );
  ```

  No navigation call follows — the router's `refreshListenable` picks up the
  session change and redirects to the shell on its own. This is what makes
  the splash → login → shell guard flow demonstrable with zero backend: swap
  the body of `_authenticate` for a real sign-in call once you have one, and
  map its response into a session token + `CurrentUser`.

  The screen also demonstrates biometric quick sign-in end-to-end (already
  wired, not a stub): on open it prefills the remembered email, shows a
  biometric button when the device supports it, and — if a full credential
  pair is saved and the screen wasn't just reached via an explicit sign-out —
  auto-prompts a scan after a short settle delay. A successful scan re-runs
  `_authenticate` with the saved email/password. `BiometricAutoPromptGate` (in
  the same file) is an in-memory, one-shot flag that suppresses only the
  *auto*-prompt right after an explicit sign-out (the manual button keeps
  working); a fresh app launch after a session expiry (not a sign-out)
  resumes auto-prompting.

- **`forgot_password_screen.dart`** — submit is `// TODO: call your backend`
  to request a reset OTP; today it just delays and navigates to OTP
  verification unconditionally.
- **`otp_verification_screen.dart`** — the 6-digit code is **never actually
  checked here**; it's carried forward to the reset-password screen, since a
  real backend typically validates the code as part of the reset call itself,
  not a separate verify step. `// TODO: call your backend` marks where to
  request another OTP on resend.
- **`reset_password_screen.dart`** — submit is `// TODO: call your backend` to
  reset the password using the carried-forward email + code; today it just
  delays and navigates back to login with a success toast.

None of the three non-login screens touch `SessionManager` — only login does,
because only login is meant to end in an authenticated session.

## Biometric quick re-login

[`BiometricService`](../lib/core/security/biometric_service.dart) wraps
`local_auth` (`isDeviceSupported` + `canCheckBiometrics` +
`getAvailableBiometrics`) and swallows every `PlatformException` (no
hardware, not enrolled, locked out, cancelled) into a plain `false`/`null`, so
callers never need try/catch:

- `isAvailable()` — whether usable biometric hardware is enrolled.
- `availableKind()` — `BiometricKind.face` or `.fingerprint` (fingerprint is
  also the fallback when the platform only reports a generic strong/weak
  class), for picking the matching glyph in the UI.
- `authenticate(reason)` — prompts a scan (`biometricOnly: true`,
  `stickyAuth: true`); `true` only on a successful scan.

This is **quick re-login with the last-saved password, not a passwordless
flow**: a successful scan just re-runs the same local `_authenticate()` with
the credentials `CredentialStore` already has. It cannot run without a prior
password sign-in on the device (there's nothing to unlock otherwise) — see
[`login_screen.dart`](#auth-ui-scaffolding) above for exactly how it's wired
into the login screen.

`CredentialStore` (backed by `SecureStorage`) persists the email/password
used at the last successful login — "remember me" is always on, there's no
toggle. `SessionManager.signOut()` only clears the **session token**; it
leaves `CredentialStore` untouched, so biometric quick-login (and email
prefill) keep working after both a session expiry and an explicit sign-out.
`CredentialStore.clearPassword()` (keeps the email, for prefill only) and
`.clear()` (forgets both) exist to disable it explicitly, but nothing in the
template currently calls either — there's no user-facing "forget me" setting
yet.

## Storage

Both the session token and remembered credentials live **only** in
`flutter_secure_storage` (platform keystore/Keychain) — never in
`shared_preferences`, Drift, or anywhere else. `SecureStorageKeys` is now
just:

```dart
abstract final class SecureStorageKeys {
  static const sessionToken = 'session_token';
  static const savedEmail = 'saved_email';
  static const savedPassword = 'saved_password';
}
```

That's the complete list — there is no `accessToken`/`refreshToken` pair (see
[Token/refresh model](#token-refresh-model-extension-point) below) and no
chat/E2EE key material of any kind. Add keys here alongside these as your
backend's session model grows.

## Token/refresh model (extension point)

There is no refresh token, no token expiry tracking, and no rotation logic
anywhere in this template. `SessionManager.sessionToken` is a single opaque
string; `AuthInterceptor` (see
[04 · Networking & API](04-networking-and-api.md#authinterceptor--thin-by-design))
attaches it as `Authorization: Bearer <sessionToken>` and has no `onError`
401-handling at all. If your backend issues a short-lived access token plus a
longer-lived refresh token:

1. Extend `SessionManager` to hold the extra value(s) — a refresh token,
   an expiry timestamp, whatever your backend gives you.
2. Extend `AuthInterceptor` into a `QueuedInterceptor` with an `onError`
   override that refreshes once on a 401 (queuing concurrent requests so they
   don't stampede the refresh endpoint) and replays the original request.
   Use a separate bare `Dio` for the refresh call itself so it can't recurse
   through the same interceptor.
3. Decide what a refresh *failure* means for your app (typically:
   `sessionManager.signOut()`, so the router redirects to login).

None of this is guessed at in the shipped code — there's no
`{accessToken, refreshToken}` response shape assumed anywhere, because the
template doesn't know your backend's shape.

## Security practices already in this codebase

- **Tokens and remembered credentials** live only in `flutter_secure_storage`
  — never in `shared_preferences` or the Drift DB.
- **Logs redact the `Authorization` header** (see
  [`logging_interceptor.dart`](../lib/core/network/interceptors/logging_interceptor.dart)),
  and network logging is disabled by default in the `prod` flavor (`Env.enableLogging`).
- **`.env` files hold non-secret config only** (base URL, timeouts, the
  logging flag). They're bundled into the binary — never put real API
  secrets there.
- **Client-side role checks are UX only** — see [`RoleGate`](#rolegate) above.

## Do / don't

- ✅ Read roles via `currentUserProvider`/`CurrentUser.roles`, never by
  decoding a token client-side.
- ✅ Gate a whole subtree with `RoleGate`; gate a single inline condition with
  `ref.watch(currentUserProvider)?.roles.contains('x') ?? false`.
- ✅ Remember that hiding a route's entry point is not the same as guarding
  the route — a role-restricted screen still renders if reached directly
  (see [Route guards](#route-guards)).
- ✅ Call `SessionManager.markAuthenticated`/`signOut` from wherever you add
  your real sign-in/sign-out logic — nothing else needs to change to keep the
  router in sync, since it reacts to `SessionManager` directly.
- ❌ Don't treat any client-side role/roles check as a security boundary —
  your backend must independently enforce it.
- ❌ Don't store a token or credential outside `SecureStorage`.
- ❌ Don't assume a `Role` enum, a `/me` endpoint, or a refresh-token shape
  exists anywhere in this template — they don't; see the extension points
  above.

## Wiring your backend

When you connect a real backend, expect to decide/implement:

1. **Token shape** — what `sessionToken` actually is (JWT, opaque id, …) and
   whether you need a refresh token / expiry alongside it (extend
   `SessionManager` and `SecureStorageKeys` if so).
2. **Refresh strategy** — if your backend has one, implement it in
   `AuthInterceptor` per [Token/refresh model](#token-refresh-model-extension-point).
   If it doesn't (e.g. a long-lived token, or a cookie session), you may need
   nothing here at all.
3. **Role values** — define the actual role strings your backend uses and
   populate `CurrentUser.roles` when mapping your backend's user payload;
   `RoleGate` needs no changes to work with whatever values you pick.
4. **A real login call** — replace the body of `_authenticate()` in
   `login_screen.dart` with a request through a real auth repository/data
   source (add `features/auth/data` + `domain`, following the
   `features/_template` pattern), and only call
   `credentials.save(...)`/`session.markAuthenticated(...)` after it
   succeeds. Do the equivalent for forgot-password/OTP/reset-password's
   `// TODO` markers.
5. **Cold-start user hydration** — if your backend has a "who am I" endpoint,
   call it after `restore()` resolves to `authenticated` so `currentUser`
   isn't `null` until the next sign-in (see
   [Session lifecycle](#session-lifecycle) above).
