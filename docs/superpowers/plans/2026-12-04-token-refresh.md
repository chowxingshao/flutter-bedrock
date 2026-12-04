# Token Refresh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A 401 silently renews the session once and replays the request; a refused renewal lands on login with a localized notice; opening the app offline keeps the session.

**Architecture:** A backend-agnostic `SessionRefreshInterceptor` in `lib/core/network/interceptors/` sits between `AuthInterceptor` and `RetryInterceptor`. It calls whatever `SessionRefresher` the composition root registered on a `SessionRefreshBridge`, shares one in-flight refresh across concurrent 401s, and uses a refresh epoch so a request sent before the latest refresh is replayed without refreshing again. The demo auth repository implements `SessionRefresher` against a mock backend that issues short-lived access tokens and single-use refresh tokens.

**Tech Stack:** Flutter 3.44.6, Dart, Dio 5.9, Riverpod 3.2.1, GetIt, flutter_secure_storage, mocktail, OpenAPI Generator (dart-dio).

**Spec:** `docs/superpowers/specs/2026-12-04-token-refresh-design.md`

## Global Constraints

- Android/iOS only. Branch `feat/token-refresh`. Do not push, open a PR, merge or release without the owner's explicit go-ahead.
- `lib/core` must not import `features`, `demo` or `catalog` (`dart run tool/check_architecture.dart`).
- Riverpod exposes state/services; GetIt stays at infrastructure/composition boundaries. Network access goes through the configured `Dio` behind `BaseApi` or the generated client. Domain repositories return `Result`.
- Every user-facing string goes in `app_en.arb`, `app_ms.arb` and `app_zh.arb`; run `flutter gen-l10n`; generated output is committed, never hand-edited.
- Screens use shared controls from `lib/shared/widgets`, semantic tokens (`AppSpacing`, …) and `AppIcons`.
- Never log or persist secrets: no tokens, request bodies or query strings in logs; no passwords persisted.
- Optional services must not initialize while disabled: with `ENABLE_AUTH=false` no refresher is constructed or registered.
- No new dependencies; no unrelated upgrades.
- CHANGELOG entry dated in Kuala Lumpur time. Every commit ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Never delete or rename `// bedrock:anchor` lines.
- Report unavailable device/macOS checks honestly.

---

## File map

| File | Task | Responsibility |
| --- | --- | --- |
| `lib/core/storage/secure_storage.dart` | 1 | `SecureStorageKeys.refreshToken` |
| `lib/core/session/session_manager.dart` | 1 | refresh token, `updateTokens`, `setCurrentUser`, `expireSession`, `SignOutReason` |
| `lib/core/session/auth_status_provider.dart` (new) | 1 | `authStatusProvider` |
| `lib/core/session/session_refresher.dart` (new) | 2 | `SessionRefresher`, `SessionRefreshBridge`, `isTransientFailure` |
| `lib/core/network/interceptors/error_interceptor.dart` | 2 | keep an `AppException` already on the error |
| `lib/core/network/base_api.dart` | 2 | `BaseApi.skipRefresh` |
| `lib/core/network/interceptors/session_refresh_interceptor.dart` (new) | 3 | the refresh flow |
| `lib/core/network/dio_client.dart` | 3 | `buildInterceptors`, chain order |
| `lib/core/network/interceptors/auth_interceptor.dart` | 3 | doc comment only |
| `lib/core/di/injector.dart` | 3 | register `SessionRefreshBridge` |
| `lib/demo/mock_backend.dart` | 4 | expiring access tokens, `/auth/refresh`, dev expiry |
| `lib/demo/mock_backend_provider.dart` (new) | 4 | `mockBackendProvider` |
| `lib/features/auth/domain/auth_repository.dart` | 5 | `loadCurrentUser` |
| `lib/features/auth/data/demo_auth_repository.dart` | 5 | refresh, restore classification, logout |
| `lib/app/composition/auth_composition.dart` (new) | 5 | `composeAuth` |
| `lib/bootstrap.dart` | 5 | uses `composeAuth`, registers `MockBackend` |
| `lib/features/auth/data/auth_user_loader.dart` (new) | 6 | fills `currentUser` on reconnect/resume |
| `lib/app/app.dart` | 6 | watches the loader when auth is on |
| `lib/app/router/route_policy.dart`, `app_router.dart` | 7 | expiry redirect from any page |
| `lib/features/auth/presentation/screens/login_screen.dart` | 7 | expired notice |
| `lib/app/screens/settings_screen.dart` | 7 | status-based sign-in state, offline text, dev actions |
| `lib/l10n/app_{en,ms,zh}.arb` + generated | 7 | five new keys |
| `openapi/openapi.yaml`, `packages/bedrock_api/**` | 8 | `/auth/refresh`, `refreshToken` |
| `integration_test/bedrock_test.dart` | 5, 9 | composition helper; two refresh flows |
| `docs/**`, `CHANGELOG.md` | 10 | guides, rulebook, roadmap, changelog |

---

### Task 0: Toolchain precondition and baseline

**Files:** none changed.

- [ ] **Step 1: Confirm the toolchain**

Run: `flutter --version`
Expected: `Flutter 3.44.6`. If it shows anything else, STOP and tell the owner; the plan requires 3.44.6 (the OpenAPI drift check in Task 8 depends on it).

- [ ] **Step 2: Fetch packages and run the baseline**

Run: `flutter pub get` then `git status --short` (expected: clean; if `pubspec.lock` changed, stop and report the diff instead of committing it).
Run: `flutter test`
Expected: all tests pass. Record the count. Note whether `test/goldens/shared_widgets_golden_test.dart` passes: on 3.44.6 the two `AppEmptyState` goldens are expected to pass now; record the result for Task 10 (it tells us whether the earlier mismatch was the Flutter version or the OS).

- [ ] **Step 3: Baseline guards**

Run: `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_rulebook.dart`.
Expected: all clean. Report anything that is not, before Task 1.

---

### Task 1: SessionManager holds a refresh token and records why the session ended

**Files:**
- Modify: `lib/core/storage/secure_storage.dart`
- Modify: `lib/core/session/session_manager.dart`
- Create: `lib/core/session/auth_status_provider.dart`
- Test: `test/core/session/session_manager_test.dart`

**Interfaces:**
- Produces:
  - `SecureStorageKeys.refreshToken = 'flutter_bedrock.refresh_token'`
  - `enum SignOutReason { user, expired }`
  - `SessionManager.refreshToken: String?`, `SessionManager.lastSignOutReason: SignOutReason?`
  - `Future<void> markAuthenticated({required String sessionToken, String? refreshToken, CurrentUser? user})`
  - `Future<void> updateTokens({required String sessionToken, String? refreshToken})`
  - `void setCurrentUser(CurrentUser user)`
  - `Future<void> expireSession()`, `Future<void> signOut()`, `void acknowledgeSignOutReason()`
  - `final authStatusProvider = Provider<AuthStatus>(...)`

- [ ] **Step 1: Write the failing tests**

Append to `test/core/session/session_manager_test.dart` inside `main()` (the file's `setUp` already stubs `write`, `delete` and `clear`):

```dart
  group('refresh token', () {
    test('restore() loads the refresh token', () async {
      when(
        () => storage.read(SecureStorageKeys.sessionToken),
      ).thenAnswer((_) async => 'access');
      when(
        () => storage.read(SecureStorageKeys.refreshToken),
      ).thenAnswer((_) async => 'refresh');

      await session.restore();

      expect(session.refreshToken, 'refresh');
    });

    test('markAuthenticated stores both tokens and clears the reason', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      await session.expireSession();
      await session.markAuthenticated(sessionToken: 'a2', refreshToken: 'r2');

      expect(session.refreshToken, 'r2');
      expect(session.lastSignOutReason, isNull);
      verify(() => storage.write(SecureStorageKeys.refreshToken, 'r2')).called(1);
    });

    test('updateTokens replaces tokens without notifying', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      await session.updateTokens(sessionToken: 'a2', refreshToken: 'r2');

      expect(session.sessionToken, 'a2');
      expect(session.refreshToken, 'r2');
      expect(session.status, AuthStatus.authenticated);
      expect(notified, 0);
    });

    test('updateTokens does nothing once signed out', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      await session.signOut();
      clearInteractions(storage);

      await session.updateTokens(sessionToken: 'a2', refreshToken: 'r2');

      expect(session.sessionToken, isNull);
      verifyNever(() => storage.write(any(), any()));
    });

    test('a sign-out during updateTokens leaves no token in storage', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      final gate = Completer<void>();
      when(
        () => storage.write(SecureStorageKeys.sessionToken, 'a2'),
      ).thenAnswer((_) => gate.future);

      final update = session.updateTokens(sessionToken: 'a2', refreshToken: 'r2');
      await session.signOut();
      gate.complete();
      await update;

      expect(session.sessionToken, isNull);
      verify(() => storage.delete(SecureStorageKeys.sessionToken)).called(2);
    });
  });

  group('ending a session', () {
    test('expireSession clears both tokens and records expired', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');

      await session.expireSession();

      expect(session.status, AuthStatus.unauthenticated);
      expect(session.sessionToken, isNull);
      expect(session.refreshToken, isNull);
      expect(session.lastSignOutReason, SignOutReason.expired);
      verify(() => storage.delete(SecureStorageKeys.refreshToken)).called(1);
    });

    test('expireSession twice notifies once', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      await Future.wait([session.expireSession(), session.expireSession()]);

      expect(notified, 1);
    });

    test('signOut records user, not expired', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');

      await session.signOut();

      expect(session.lastSignOutReason, SignOutReason.user);
      expect(session.refreshToken, isNull);
    });

    test('acknowledgeSignOutReason clears the reason', () async {
      await session.markAuthenticated(sessionToken: 'a');
      await session.expireSession();

      session.acknowledgeSignOutReason();

      expect(session.lastSignOutReason, isNull);
    });
  });

  group('setCurrentUser', () {
    const user = CurrentUser(id: '1', displayName: 'Ana');

    test('fills the user and notifies, tokens unchanged', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      session.setCurrentUser(user);

      expect(session.currentUser, user);
      expect(session.sessionToken, 'a');
      expect(notified, 1);
    });

    test('does nothing when signed out', () {
      session.setCurrentUser(user);
      expect(session.currentUser, isNull);
    });
  });

  test('reload() also re-reads the refresh token', () async {
    when(
      () => storage.read(SecureStorageKeys.sessionToken),
    ).thenAnswer((_) async => 'a');
    when(
      () => storage.read(SecureStorageKeys.refreshToken),
    ).thenAnswer((_) async => 'r-new');

    await session.reload();

    expect(session.refreshToken, 'r-new');
  });
```

Add `import 'dart:async';` at the top of the file.

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/core/session/session_manager_test.dart`
Expected: compile errors (`refreshToken`, `SignOutReason`, `updateTokens`, `expireSession`, `setCurrentUser`, `acknowledgeSignOutReason` undefined).

- [ ] **Step 3: Add the storage key**

In `lib/core/storage/secure_storage.dart`, inside `SecureStorageKeys`, after `sessionToken`:

```dart
  /// The refresh token persisted by [SessionManager], when the backend issues
  /// one. Read only by the auth repository's `SessionRefresher`.
  static const refreshToken = 'flutter_bedrock.refresh_token';
```

and change the `sessionToken` doc comment's last sentence to: `The access token sent as the bearer token.`

- [ ] **Step 4: Implement SessionManager**

Replace the body of `lib/core/session/session_manager.dart` from the class doc comment down with:

```dart
/// Why the last session ended. Read once by the login screen.
enum SignOutReason {
  /// The user signed out.
  user,

  /// The backend refused to renew the session (see `SessionRefreshInterceptor`).
  expired,
}

/// Single source of truth for the user's authentication state.
///
/// - Persists the **access token** ([sessionToken]) and, when the backend
///   issues one, a **refresh token** in [SecureStorage], caching both in
///   memory for synchronous reads by the interceptors.
/// - Holds an optional in-app [CurrentUser], filled by the auth repository
///   (sign-in, restore, or later via [setCurrentUser]). It may be `null` while
///   [status] is authenticated, for example after an offline cold start.
/// - Extends [ChangeNotifier] so it can be GoRouter's `refreshListenable`.
///
/// AuthRepository owns backend-specific sign-in, refresh and restoration
/// policy; this class only stores the result. No passwords are persisted.
class SessionManager extends ChangeNotifier {
  SessionManager(this._secureStorage);

  final SecureStorage _secureStorage;

  AuthStatus _status = AuthStatus.unknown;
  String? _sessionToken;
  String? _refreshToken;
  CurrentUser? _currentUser;
  SignOutReason? _lastSignOutReason;

  AuthStatus get status => _status;
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// The access token, sent as `Authorization: Bearer <sessionToken>`.
  String? get sessionToken => _sessionToken;

  /// The refresh token, if the backend issued one.
  String? get refreshToken => _refreshToken;

  /// The signed-in user, if known.
  CurrentUser? get currentUser => _currentUser;

  /// Why the last session ended, until [acknowledgeSignOutReason] or the next
  /// sign-in. In memory only.
  SignOutReason? get lastSignOutReason => _lastSignOutReason;

  /// Loads any persisted session into memory. Call once during bootstrap.
  Future<void> restore() async {
    _sessionToken = await _secureStorage.read(SecureStorageKeys.sessionToken);
    _refreshToken = await _secureStorage.read(SecureStorageKeys.refreshToken);
    _status = _sessionToken == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    notifyListeners();
  }

  /// Persists a new session and flips status to authenticated.
  Future<void> markAuthenticated({
    required String sessionToken,
    String? refreshToken,
    CurrentUser? user,
  }) async {
    _sessionToken = sessionToken;
    _refreshToken = refreshToken;
    _currentUser = user;
    _lastSignOutReason = null;
    await _secureStorage.write(SecureStorageKeys.sessionToken, sessionToken);
    if (refreshToken == null) {
      await _secureStorage.delete(SecureStorageKeys.refreshToken);
    } else {
      await _secureStorage.write(SecureStorageKeys.refreshToken, refreshToken);
    }
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  /// Replaces the tokens after a refresh. Does not change [status] or
  /// [currentUser] and does not notify. Does nothing unless authenticated, so
  /// a sign-out that lands during a refresh is not undone.
  Future<void> updateTokens({
    required String sessionToken,
    String? refreshToken,
  }) async {
    if (!isAuthenticated) return;
    _sessionToken = sessionToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    await _secureStorage.write(SecureStorageKeys.sessionToken, sessionToken);
    if (refreshToken != null) {
      await _secureStorage.write(SecureStorageKeys.refreshToken, refreshToken);
    }
    // A sign-out may have run while the writes were pending; make sure the
    // writes did not put the tokens back.
    if (!isAuthenticated) await _deleteTokens();
  }

  /// Fills in the user once it is known (for example after reconnecting).
  /// Does nothing unless authenticated.
  void setCurrentUser(CurrentUser user) {
    if (!isAuthenticated) return;
    _currentUser = user;
    notifyListeners();
  }

  /// Re-reads the persisted tokens into memory (after resume, in case a
  /// background isolate rotated them). Doesn't change [status].
  Future<void> reload() async {
    final token = await _secureStorage.read(SecureStorageKeys.sessionToken);
    if (token != null) _sessionToken = token;
    final refresh = await _secureStorage.read(SecureStorageKeys.refreshToken);
    if (refresh != null) _refreshToken = refresh;
  }

  /// Ends a session the backend refused to renew. Does nothing unless
  /// authenticated, so several failing requests expire it once.
  Future<void> expireSession() async {
    if (!isAuthenticated) return;
    await _end(SignOutReason.expired);
  }

  /// Signs out and clears any legacy remembered credentials.
  Future<void> signOut() => _end(SignOutReason.user);

  /// Clears [lastSignOutReason] without notifying (the login screen calls
  /// this after showing the expired notice once).
  void acknowledgeSignOutReason() => _lastSignOutReason = null;

  Future<void> _end(SignOutReason reason) async {
    _sessionToken = null;
    _refreshToken = null;
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _lastSignOutReason = reason;
    await _deleteTokens();
    await _secureStorage.delete(SecureStorageKeys.savedPassword);
    await _secureStorage.delete(SecureStorageKeys.savedEmail);
    notifyListeners();
  }

  Future<void> _deleteTokens() async {
    await _secureStorage.delete(SecureStorageKeys.sessionToken);
    await _secureStorage.delete(SecureStorageKeys.refreshToken);
  }
}
```

Keep the `AuthStatus` enum and imports above it unchanged.

- [ ] **Step 5: Add authStatusProvider**

Create `lib/core/session/auth_status_provider.dart`:

```dart
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The session's [AuthStatus], rebuilding watchers whenever it changes.
///
/// Use this, not `currentUserProvider != null`, to decide whether the user is
/// signed in: the user can be unknown while the session is valid (offline
/// cold start).
final authStatusProvider = Provider<AuthStatus>((ref) {
  final session = ref.watch(sessionManagerProvider);
  void listener() => ref.invalidateSelf();
  session.addListener(listener);
  ref.onDispose(() => session.removeListener(listener));
  return session.status;
});
```

Add to the session manager test file:

```dart
  test('authStatusProvider follows the session', () async {
    final container = ProviderContainer(
      overrides: [sessionManagerProvider.overrideWithValue(session)],
    );
    addTearDown(container.dispose);
    expect(container.read(authStatusProvider), AuthStatus.unknown);

    await session.markAuthenticated(sessionToken: 'a');

    expect(container.read(authStatusProvider), AuthStatus.authenticated);
  });
```

with imports `package:flutter_bedrock/core/di/providers.dart`, `package:flutter_bedrock/core/session/auth_status_provider.dart`, `package:flutter_riverpod/flutter_riverpod.dart`.

- [ ] **Step 6: Run the tests**

Run: `flutter test test/core/session/session_manager_test.dart`
Expected: PASS. Then `flutter test` — expected: PASS (existing callers of `markAuthenticated` still compile because `refreshToken` is optional). If a test that calls `signOut()` on a session built with an unstubbed mocktail `SecureStorage` now fails on `delete(refreshToken)`, stub `delete(any())` in that test's setup.

- [ ] **Step 7: Format, analyze, commit**

```bash
dart format lib/core/session lib/core/storage test/core/session
flutter analyze --fatal-infos --fatal-warnings
git add lib/core/session lib/core/storage/secure_storage.dart test/core/session
git commit -m "feat(session): store a refresh token and record why a session ended" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Refresher contract, transient classification, skipRefresh flag, ErrorInterceptor keeps typed errors

**Files:**
- Create: `lib/core/session/session_refresher.dart`
- Modify: `lib/core/network/interceptors/error_interceptor.dart`
- Modify: `lib/core/network/base_api.dart:30-31`
- Test: `test/core/session/session_refresher_test.dart` (new), `test/core/network/error_interceptor_test.dart` (new)

**Interfaces:**
- Produces:
  - `abstract interface class SessionRefresher { Future<void> refresh(); }`
  - `class SessionRefreshBridge { SessionRefresher? get current; void Function() register(SessionRefresher refresher); }`
  - `bool isTransientFailure(AppException error)` — true for `NetworkException`, `TimeoutException`, `CancelledException`, `ServerException`, `MaintenanceException`.
  - `BaseApi.skipRefresh` → `{'x-skip-refresh': 'true'}`
  - `ErrorInterceptor` passes through a `DioException` whose `error` is already an `AppException`.

- [ ] **Step 1: Write the failing tests**

Create `test/core/session/session_refresher_test.dart`:

```dart
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_test/flutter_test.dart';

class _Refresher implements SessionRefresher {
  @override
  Future<void> refresh() async {}
}

void main() {
  group('SessionRefreshBridge', () {
    test('register makes the refresher current; unregister removes it', () {
      final bridge = SessionRefreshBridge();
      final refresher = _Refresher();
      final unregister = bridge.register(refresher);
      expect(bridge.current, same(refresher));
      unregister();
      expect(bridge.current, isNull);
    });

    test('a stale unregister does not remove a newer refresher', () {
      final bridge = SessionRefreshBridge();
      final first = bridge.register(_Refresher());
      final second = _Refresher();
      bridge.register(second);
      first();
      expect(bridge.current, same(second));
    });
  });

  test('isTransientFailure separates connectivity and server faults', () {
    expect(isTransientFailure(const NetworkException('x')), isTrue);
    expect(isTransientFailure(const TimeoutException('x')), isTrue);
    expect(isTransientFailure(const CancelledException('x')), isTrue);
    expect(isTransientFailure(const ServerException('x')), isTrue);
    expect(isTransientFailure(const MaintenanceException('x')), isTrue);
    expect(isTransientFailure(const UnauthorizedException('x')), isFalse);
    expect(isTransientFailure(const ForbiddenException('x')), isFalse);
    expect(isTransientFailure(const NotFoundException('x')), isFalse);
    expect(isTransientFailure(const UnknownException('x')), isFalse);
  });
}
```

Before writing it, open `lib/core/error/app_exception.dart` and confirm each constructor used above takes a positional message and is `const`; if `ServerException` or `ValidationException` require extra named arguments, add them (for example `statusCode: 500`) — adjust the test only, not the classes.

Create `test/core/network/error_interceptor_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

class _Handler extends ErrorInterceptorHandler {
  DioException? passed;
  @override
  void next(DioException err) => passed = err;
}

void main() {
  test('maps a raw DioException to an AppException', () {
    final handler = _Handler();
    ErrorInterceptor().onError(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      ),
      handler,
    );
    expect(handler.passed!.error, isA<NetworkException>());
  });

  test('keeps an AppException that is already attached', () {
    final handler = _Handler();
    const typed = NetworkException('offline during refresh');
    ErrorInterceptor().onError(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 401,
        ),
        type: DioExceptionType.badResponse,
        error: typed,
      ),
      handler,
    );
    expect(handler.passed!.error, same(typed));
  });
}
```

Add to `test/core/network/base_api_test.dart` (inside `main()`):

```dart
  test('skipRefresh is a header the refresh interceptor consumes', () {
    expect(BaseApi.skipRefresh, {'x-skip-refresh': 'true'});
  });
```

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/core/session/session_refresher_test.dart test/core/network/error_interceptor_test.dart test/core/network/base_api_test.dart`
Expected: compile errors for `session_refresher.dart` and `skipRefresh`; the "keeps an AppException" test fails once those compile.

- [ ] **Step 3: Implement the contract**

Create `lib/core/session/session_refresher.dart`:

```dart
import 'package:flutter_bedrock/core/error/app_exception.dart';

/// Renews the session after a 401, or throws.
///
/// Implemented by the auth repository and registered on the
/// [SessionRefreshBridge] by the composition root. The requests it makes must
/// pass `BaseApi.skipAuth` and `BaseApi.skipRefresh`: otherwise its own 401
/// would wait for this very refresh and never settle.
///
/// Throw an [AppException]: a transient one ([isTransientFailure]) keeps the
/// session; any other expires it.
abstract interface class SessionRefresher {
  Future<void> refresh();
}

/// Lets the network layer reach the active [SessionRefresher] without
/// importing the auth feature. `Dio` is built before the auth repository
/// exists, so the interceptor reads [current] at call time.
class SessionRefreshBridge {
  SessionRefresher? _current;

  /// The registered refresher, or `null` when auth is disabled.
  SessionRefresher? get current => _current;

  /// Makes [refresher] current. The returned function unregisters it, unless
  /// a newer refresher has replaced it since.
  void Function() register(SessionRefresher refresher) {
    _current = refresher;
    return () {
      if (identical(_current, refresher)) _current = null;
    };
  }
}

/// Whether [error] says nothing about the session itself: no connection, a
/// timeout, a cancellation or a server fault. A refresh that fails this way
/// keeps the session; any other failure expires it.
bool isTransientFailure(AppException error) =>
    error is NetworkException ||
    error is TimeoutException ||
    error is CancelledException ||
    error is ServerException ||
    error is MaintenanceException;
```

- [ ] **Step 4: ErrorInterceptor keeps typed errors**

Replace the body of `onError` in `lib/core/network/interceptors/error_interceptor.dart`:

```dart
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // An earlier interceptor (the session refresh) may already have attached
    // the precise failure, e.g. "offline" for a 401 whose refresh could not
    // reach the server. Keep it rather than re-deriving one from the status.
    if (err.error is AppException) {
      handler.next(err);
      return;
    }
    handler.next(err.copyWith(error: mapDioException(err)));
  }
```

Add `import 'package:flutter_bedrock/core/error/app_exception.dart';` and append to the class doc comment: `An AppException already on the error is kept.`

- [ ] **Step 5: BaseApi.skipRefresh**

In `lib/core/network/base_api.dart`, after `skipAuth`:

```dart
  /// Header marking a request that must not trigger a session refresh on 401
  /// (sign-in, sign-out, and a `SessionRefresher`'s own calls). Combine with
  /// [skipAuth] where both apply: `{...BaseApi.skipAuth, ...BaseApi.skipRefresh}`.
  static Map<String, dynamic> get skipRefresh => {'x-skip-refresh': 'true'};
```

- [ ] **Step 6: Run the tests**

Run: `flutter test test/core/session test/core/network`
Expected: PASS.

- [ ] **Step 7: Format, analyze, check boundaries, commit**

```bash
dart format lib/core test/core
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
git add lib/core test/core
git commit -m "feat(network): session refresher contract, skipRefresh flag; ErrorInterceptor keeps typed errors" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: SessionRefreshInterceptor and the interceptor chain

**Files:**
- Create: `lib/core/network/interceptors/session_refresh_interceptor.dart`
- Modify: `lib/core/network/dio_client.dart`
- Modify: `lib/core/network/interceptors/auth_interceptor.dart` (doc comment)
- Modify: `lib/core/di/injector.dart`
- Test: `test/core/network/session_refresh_interceptor_test.dart` (new)

**Interfaces:**
- Consumes (Task 1): `SessionManager.isAuthenticated`, `expireSession()`, `updateTokens(...)`, `markAuthenticated(...)`. (Task 2): `SessionRefresher`, `SessionRefreshBridge`, `isTransientFailure`, `BaseApi.skipRefresh`, `AuthInterceptor.skipAuthExtra`.
- Produces:
  - `class SessionRefreshInterceptor extends Interceptor` with constructor `SessionRefreshInterceptor({required Dio dio, required SessionManager sessionManager, required SessionRefreshBridge bridge, AppLogger? logger})` and constants `skipRefreshHeader = 'x-skip-refresh'`, `skipRefreshExtra = 'bedrock.skipRefresh'`, `epochExtra = 'bedrock.refreshEpoch'`, `retriedExtra = 'bedrock.refreshRetried'`.
  - `List<Interceptor> buildInterceptors({required Dio dio, required SessionManager sessionManager, required SessionRefreshBridge bridge, required AppLogger logger, required bool enableLogging, Future<bool> Function()? isOnline})` in `dio_client.dart`.
  - `buildDio(..., required SessionRefreshBridge bridge, ...)`.
  - `getIt<SessionRefreshBridge>()` registered in `configureDependencies`.

- [ ] **Step 1: Write the failing tests**

Create `test/core/network/session_refresh_interceptor_test.dart`:

```dart
// Only Completer: dart:async's TimeoutException would clash with the app's.
import 'dart:async' show Completer;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Replies with [respond]'s status. A path in [holds] waits for its
/// completer before replying, so a test can make a 401 arrive late.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final int Function(RequestOptions options) respond;
  final holds = <String, Completer<void>>{};

  /// The Authorization header as sent on each attempt, recorded by value.
  final authHeaders = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    authHeaders.add(options.headers['Authorization']);
    await holds.remove(options.path)?.future;
    return ResponseBody.fromString(
      '{"ok":true}',
      respond(options),
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Refresher implements SessionRefresher {
  _Refresher(this.session);
  final SessionManager session;
  int calls = 0;
  Completer<void>? gate;
  Object? error;

  @override
  Future<void> refresh() async {
    calls++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    await session.updateTokens(sessionToken: 'new', refreshToken: 'r-new');
  }
}

class _Recording implements LogTransport {
  final entries = <LogEntry>[];
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => entries.add(entry);
}

int _newTokenOk(RequestOptions o) =>
    o.headers['Authorization'] == 'Bearer new' ? 200 : 401;

class _Harness {
  _Harness._(this.dio, this.api, this.adapter, this.session, this.refresher,
      this.bridge, this.logs);

  final Dio dio;
  final BaseApi api;
  final _Adapter adapter;
  final SessionManager session;
  final _Refresher refresher;
  final SessionRefreshBridge bridge;
  final _Recording logs;

  static Future<_Harness> create({
    int Function(RequestOptions) respond = _newTokenOk,
    bool registerRefresher = true,
  }) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'old', refreshToken: 'r-old');
    final bridge = SessionRefreshBridge();
    final refresher = _Refresher(session);
    if (registerRefresher) bridge.register(refresher);
    final logs = _Recording();
    final logger = AppLogger(
      talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
    )..addTransport(logs);
    final adapter = _Adapter(respond);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: session,
        bridge: bridge,
        logger: logger,
        enableLogging: true,
      ),
    );
    return _Harness._(dio, BaseApi(dio), adapter, session, refresher, bridge,
        logs);
  }

  Future<Result<Object?>> get(String path, {Map<String, dynamic>? headers}) =>
      api.get<Object?>(path, parser: (json) => json, headers: headers);
}

void main() {
  test('concurrent 401s share one refresh and all succeed', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();

    final results = [h.get('/a'), h.get('/b'), h.get('/c')];
    await pumpEventQueue();
    h.refresher.gate!.complete();

    for (final result in await Future.wait(results)) {
      expect(result.isSuccess, isTrue);
    }
    expect(h.refresher.calls, 1);
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer new'), hasLength(3));
  });

  test('a request sent before a finished refresh is replayed without refreshing again',
      () async {
    final h = await _Harness.create();
    final late401 = Completer<void>();
    h.adapter.holds['/b'] = late401;
    // /b is sent with the old token, and its reply is held back ...
    final b = h.get('/b');
    await pumpEventQueue();
    // ... while /a's 401 triggers a refresh that completes.
    expect((await h.get('/a')).isSuccess, isTrue);
    // /b's 401 now arrives: it was sent before that refresh, so it is only
    // replayed.
    late401.complete();
    expect((await b).isSuccess, isTrue);
    expect(h.refresher.calls, 1);
  });

  test('still 401 after a refresh expires the session once', () async {
    final h = await _Harness.create(respond: (_) => 401);

    final result = await h.get('/a');

    expect(result.errorOrNull, isA<UnauthorizedException>());
    expect(h.refresher.calls, 1);
    expect(h.session.lastSignOutReason, SignOutReason.expired);
  });

  test('skipRefresh, skipAuth and no refresher pass the 401 through', () async {
    final h = await _Harness.create(respond: (_) => 401);
    await h.get('/a', headers: BaseApi.skipRefresh);
    await h.get('/b', headers: BaseApi.skipAuth);
    expect(h.refresher.calls, 0);
    expect(h.session.isAuthenticated, isTrue);

    final noRefresher = await _Harness.create(
      respond: (_) => 401,
      registerRefresher: false,
    );
    final result = await noRefresher.get('/a');
    expect(result.errorOrNull, isA<UnauthorizedException>());
    expect(noRefresher.session.isAuthenticated, isTrue);
  });

  for (final transient in <AppException>[
    const NetworkException('offline'),
    const TimeoutException('slow'),
    const ServerException('boom'),
    const MaintenanceException('down'),
  ]) {
    test('a ${transient.runtimeType} refresh keeps the session', () async {
      final h = await _Harness.create();
      h.refresher.error = transient;

      final result = await h.get('/a');

      expect(result.errorOrNull, same(transient));
      expect(h.session.isAuthenticated, isTrue);
      h.refresher.error = null;
      expect((await h.get('/b')).isSuccess, isTrue);
      expect(h.refresher.calls, 2);
    });
  }

  for (final refused in <Object>[
    const UnauthorizedException('refresh token revoked'),
    const ForbiddenException('refresh not allowed'),
    StateError('refresher bug'),
  ]) {
    test('a refused refresh (${refused.runtimeType}) expires the session',
        () async {
      final h = await _Harness.create();
      h.refresher.gate = Completer<void>();
      h.refresher.error = refused;

      final results = [h.get('/a'), h.get('/b')];
      await pumpEventQueue();
      h.refresher.gate!.complete();

      for (final result in await Future.wait(results)) {
        expect(result.errorOrNull, isA<UnauthorizedException>());
      }
      expect(h.session.lastSignOutReason, SignOutReason.expired);
      expect(h.refresher.calls, 1);
    });
  }

  test('a sign-out during the refresh stops the replay', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();
    final pending = h.get('/a');
    await pumpEventQueue();

    await h.session.signOut();
    h.refresher.gate!.complete();

    expect((await pending).errorOrNull, isA<UnauthorizedException>());
    expect(h.session.sessionToken, isNull);
    expect(h.adapter.authHeaders, hasLength(1));
  });

  test('a caller that cancels while waiting is not replayed', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();
    final cancel = CancelToken();
    final cancelled = h.dio.get<dynamic>('/a', cancelToken: cancel);
    final other = h.get('/b');
    await pumpEventQueue();

    cancel.cancel();
    h.refresher.gate!.complete();

    await expectLater(
      cancelled,
      throwsA(isA<DioException>().having(
        (e) => e.type,
        'type',
        DioExceptionType.cancel,
      )),
    );
    expect((await other).isSuccess, isTrue);
    // The cancelled request was sent once and never replayed.
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer old'), hasLength(2));
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer new'), hasLength(1));
  });

  test('a FormData upload is replayed with its parts', () async {
    final h = await _Harness.create();
    final form = FormData.fromMap({'name': 'lamp'});

    final response = await h.dio.post<dynamic>('/upload', data: form);

    expect(response.statusCode, 200);
    expect(h.refresher.calls, 1);
  });

  test('a Stream body is not replayed; the session is kept', () async {
    final h = await _Harness.create();

    final call = h.dio.post<dynamic>(
      '/stream',
      data: Stream<List<int>>.value([1, 2, 3]),
      options: Options(headers: {Headers.contentLengthHeader: 3}),
    );

    await expectLater(call, throwsA(isA<DioException>()));
    expect(h.refresher.calls, 1);
    expect(h.session.isAuthenticated, isTrue);
    expect(h.adapter.authHeaders, hasLength(1));
  });

  test('the replay is logged once and tokens never reach a transport', () async {
    final h = await _Harness.create();
    h.refresher.error = const NetworkException(
      'refresh failed for token r-old',
    );

    await h.get('/a?secret=1');

    final text = h.logs.entries
        .map((e) => '${e.message} ${e.context} ${e.errorMessage}')
        .join('\n');
    expect(text, isNot(contains('r-old')));
    expect(text, isNot(contains('Bearer old')));
    expect(text, isNot(contains('secret=1')));
    expect(
      h.logs.entries.where((e) => e.message == 'HTTP session refresh failed'),
      hasLength(1),
    );
  });
}
```

Notes for the implementer:
- Check `Result` in `lib/core/result/result.dart` for the exact getter names (`isSuccess`, `errorOrNull`, `valueOrNull`); use whatever exists — `auth_repository_test.dart` already uses `isFailure` and `valueOrNull`. If there is no `errorOrNull`, add a local helper in the test: `AppException? errorOf(Result<Object?> r) => r is Failure<Object?> ? r.error : null;`.
- Check `LogLevel`/`LogEntry` field names in `lib/core/logging/log_entry.dart` and `log_transport.dart` and match them.
- If the redaction assertion fails because `AppLogger` does not redact `r-old` (it is not token-shaped), that is a real finding: the interceptor must log only `error.runtimeType` and `error.code`, never `error.message`. Fix the interceptor, not the test.

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/core/network/session_refresh_interceptor_test.dart`
Expected: compile error, `buildInterceptors` undefined.

- [ ] **Step 3: Implement the interceptor**

Create `lib/core/network/interceptors/session_refresh_interceptor.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';

/// Renews the session on a 401 and replays the request once.
///
/// - One refresh at a time: every 401 that arrives while a refresh runs waits
///   for the same one.
/// - A request sent before the latest refresh carried the old token: its 401
///   is expected, so it is replayed without refreshing again (the epoch).
/// - A request still unauthorised after its replay expires the session.
/// - A refresh that fails for a transient reason ([isTransientFailure]) keeps
///   the session and fails the request with that error; any other failure
///   expires the session.
/// - Requests marked `BaseApi.skipRefresh` or `BaseApi.skipAuth`, requests
///   made while signed out, and every request when no refresher is registered
///   (auth disabled) pass through untouched.
///
/// Sits after `AuthInterceptor` (so it stamps the epoch of the token just
/// attached) and before `RetryInterceptor`/`ErrorInterceptor` (so it sees the
/// raw 401). The replay re-enters the whole chain, like `RetryInterceptor`.
class SessionRefreshInterceptor extends Interceptor {
  SessionRefreshInterceptor({
    required Dio dio,
    required SessionManager sessionManager,
    required SessionRefreshBridge bridge,
    AppLogger? logger,
  }) : _dio = dio,
       _session = sessionManager,
       _bridge = bridge,
       _logger = logger;

  static const skipRefreshHeader = 'x-skip-refresh';
  static const skipRefreshExtra = 'bedrock.skipRefresh';
  static const epochExtra = 'bedrock.refreshEpoch';
  static const retriedExtra = 'bedrock.refreshRetried';

  final Dio _dio;
  final SessionManager _session;
  final SessionRefreshBridge _bridge;
  final AppLogger? _logger;

  /// How many refreshes have succeeded.
  int _epoch = 0;
  Future<void>? _inFlight;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.headers.remove(skipRefreshHeader) != null) {
      options.extra[skipRefreshExtra] = true;
    }
    // Stamped on every pass (retries reuse the options), so it always matches
    // the token AuthInterceptor attached just before.
    options.extra[epochExtra] = _epoch;
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final refresher = _bridge.current;
    if (err.response?.statusCode != 401 ||
        options.extra[skipRefreshExtra] == true ||
        options.extra[AuthInterceptor.skipAuthExtra] == true ||
        refresher == null ||
        !_session.isAuthenticated) {
      handler.next(err);
      return;
    }

    if (options.extra[retriedExtra] == true) {
      _logger?.warning(
        'HTTP request still unauthorised after refreshing the session',
        context: _context(options),
      );
      await _session.expireSession();
      handler.next(err);
      return;
    }

    final sentAt = options.extra[epochExtra] as int? ?? _epoch;
    if (sentAt >= _epoch) {
      try {
        await (_inFlight ??= _startRefresh(refresher));
      } on AppException catch (refreshError) {
        _logger?.warning(
          'HTTP session refresh failed',
          context: {
            ..._context(options),
            'refreshError': refreshError.runtimeType.toString(),
            'refreshErrorCode': refreshError.code,
          },
        );
        if (isTransientFailure(refreshError)) {
          handler.next(err.copyWith(error: refreshError));
        } else {
          await _session.expireSession();
          handler.next(err);
        }
        return;
        // A refresher that throws something else has a bug: fail safe by
        // expiring, so it cannot keep the app retrying.
        // ignore: avoid_catches_without_on_clauses
      } catch (refreshError, stackTrace) {
        _logger?.error(
          'HTTP session refresher threw a non-AppException',
          error: refreshError,
          stackTrace: stackTrace,
          context: _context(options),
        );
        await _session.expireSession();
        handler.next(err);
        return;
      }
    }

    if (!_session.isAuthenticated) {
      handler.next(err);
      return;
    }
    final cancelToken = options.cancelToken;
    if (cancelToken != null && cancelToken.isCancelled) {
      handler.next(
        DioException.requestCancelled(
          requestOptions: options,
          reason: cancelToken.cancelError?.error,
        ),
      );
      return;
    }
    final data = options.data;
    if (data is Stream) {
      // A stream body cannot be sent twice; the session is renewed, so the
      // caller can simply retry.
      handler.next(err);
      return;
    }
    if (data is FormData) options.data = data.clone();

    options.extra[retriedExtra] = true;
    _logger?.debug(
      'HTTP request unauthorised, retrying after refreshing the session',
      context: _context(options),
    );
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      // The nested chain already mapped and logged this failure.
      handler.reject(e);
    }
  }

  Future<void> _startRefresh(SessionRefresher refresher) {
    final refresh = Future<void>.sync(refresher.refresh).then((_) => _epoch++);
    // Cleared asynchronously, so even a refresher that throws synchronously
    // never leaves a settled future in [_inFlight].
    refresh.then<void>(
      (_) => _inFlight = null,
      onError: (Object _) => _inFlight = null,
    );
    return refresh;
  }

  static Map<String, Object?> _context(RequestOptions options) => {
    'method': options.method,
    'path': options.uri.path,
  };
}
```

Check `AppLogger.error`'s parameter names in `lib/core/logging/app_logger.dart:53` and match them; check `AppException` exposes `code` (it is used by `ErrorInterceptor`'s mapping as a named argument, so the getter should exist).

- [ ] **Step 4: Chain builder and buildDio**

Replace the interceptor list in `lib/core/network/dio_client.dart` with a shared builder and update the doc comment:

```dart
/// The app's interceptors, in order:
/// 1. [AuthInterceptor] - injects the bearer token.
/// 2. [SessionRefreshInterceptor] - on a 401, renews the session once and
///    replays the request (needs the raw 401, so before error mapping).
/// 3. [RetryInterceptor] - retries transient failures of safe requests; a
///    retry re-enters the chain, so the current token is attached again.
/// 4. [ErrorInterceptor] - normalises [DioException] into typed AppExceptions.
/// 5. logging - records the (possibly normalised) outcome last.
List<Interceptor> buildInterceptors({
  required Dio dio,
  required SessionManager sessionManager,
  required SessionRefreshBridge bridge,
  required AppLogger logger,
  required bool enableLogging,
  Future<bool> Function()? isOnline,
}) => [
  AuthInterceptor(sessionManager: sessionManager),
  SessionRefreshInterceptor(
    dio: dio,
    sessionManager: sessionManager,
    bridge: bridge,
    logger: logger,
  ),
  RetryInterceptor(dio: dio, isOnline: isOnline),
  ErrorInterceptor(),
  buildLoggingInterceptor(talker: logger.talker, enabled: enableLogging),
];

/// Builds the app's configured [Dio] instance (see [buildInterceptors]).
Dio buildDio({
  required Env env,
  required SessionManager sessionManager,
  required SessionRefreshBridge bridge,
  required AppLogger logger,
  HttpClientAdapter? adapter,
  Future<bool> Function()? isOnline,
}) {
  final baseOptions = BaseOptions(
    baseUrl: env.apiBaseUrl,
    connectTimeout: env.connectTimeout,
    receiveTimeout: env.receiveTimeout,
    contentType: 'application/json',
  );

  final dio = Dio(baseOptions);
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll(
    buildInterceptors(
      dio: dio,
      sessionManager: sessionManager,
      bridge: bridge,
      logger: logger,
      enableLogging: env.enableLogging,
      isOnline: isOnline,
    ),
  );
  return dio;
}
```

Add imports for `session_refresh_interceptor.dart` and `core/session/session_refresher.dart`.

- [ ] **Step 5: Register the bridge**

In `lib/core/di/injector.dart`, after `getIt.registerSingleton<SessionManager>(sessionManager);`:

```dart
  final refreshBridge = SessionRefreshBridge();
  getIt.registerSingleton<SessionRefreshBridge>(refreshBridge);
```

and pass `bridge: refreshBridge` to `buildDio`. Import `core/session/session_refresher.dart`. Add `sessionRefreshBridgeProvider` to `lib/core/di/providers.dart`:

```dart
final sessionRefreshBridgeProvider = Provider<SessionRefreshBridge>(
  (ref) => getIt<SessionRefreshBridge>(),
);
```

- [ ] **Step 6: AuthInterceptor doc comment**

Replace the "**401-refresh is a documented extension point**" paragraph and its numbered list in `lib/core/network/interceptors/auth_interceptor.dart` with:

```dart
/// It may run more than once per request (retries and refresh replays reuse
/// the same options), so flags in `extra` keep it idempotent. Renewing the
/// session on a 401 is `SessionRefreshInterceptor`'s job.
```

- [ ] **Step 7: Run the tests**

Run: `flutter test test/core/network`
Expected: PASS. Then `flutter test` — expected: PASS. If any other call site of `buildDio` fails to compile (grep `buildDio(`), pass a `SessionRefreshBridge()`.

- [ ] **Step 8: Format, analyze, guards, commit**

```bash
dart format lib/core test/core
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
git add lib/core test/core
git commit -m "feat(network): refresh the session once on 401 and replay the request" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Mock backend issues expiring access tokens and single-use refresh tokens

**Files:**
- Modify: `lib/demo/mock_backend.dart`
- Create: `lib/demo/mock_backend_provider.dart`
- Test: `test/demo/mock_backend_auth_test.dart` (new); `test/core/network/logging_test.dart` (keep passing)

**Interfaces:**
- Produces:
  - `MockBackend({DateTime Function()? clock, bool requireAuth = false, Duration accessTokenLifetime = const Duration(minutes: 2), Duration refreshTokenLifetime = const Duration(days: 7)})`
  - Login 200 body `{token, refreshToken, user}`; `POST /auth/refresh {refreshToken}` → 200 `{token, refreshToken, user}` or 401 `REFRESH_INVALID`; expired access token → 401 `SESSION_EXPIRED`.
  - `void expireAccessTokens()`, `void expireAllSessions()`
  - `final mockBackendProvider = Provider<MockBackend?>(...)`
  - Token shape (demo only): `<account>.a.<issuedMillis>.<serial>` and `<account>.r.<issuedMillis>.<serial>`, where `<account>` is `demo-admin` or `demo-viewer`. Self-describing so a stored session survives an app restart (the backend is in memory).

- [ ] **Step 1: Write the failing tests**

Create `test/demo/mock_backend_auth_test.dart`:

```dart
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late MockBackend backend;

  setUp(() {
    now = DateTime.utc(2026, 12, 4, 9);
    backend = MockBackend(clock: () => now, requireAuth: true);
  });

  Future<Map<String, dynamic>> login() async {
    final response = await backend.handle(
      method: 'POST',
      path: '/auth/login',
      body: {'email': 'admin@example.com', 'password': 'demo1234'},
    );
    return response.body! as Map<String, dynamic>;
  }

  Future<MockResponse> me(String token) => backend.handle(
    method: 'GET',
    path: '/auth/me',
    headers: {'Authorization': 'Bearer $token'},
  );

  Future<MockResponse> refresh(String token) => backend.handle(
    method: 'POST',
    path: '/auth/refresh',
    body: {'refreshToken': token},
  );

  test('login returns an access and a refresh token', () async {
    final session = await login();
    expect(session['token'], isA<String>());
    expect(session['refreshToken'], isA<String>());
    expect((await me(session['token'] as String)).statusCode, 200);
  });

  test('an access token expires after its lifetime', () async {
    final session = await login();
    now = now.add(const Duration(minutes: 2));
    final response = await me(session['token'] as String);
    expect(response.statusCode, 401);
    expect((response.body! as Map)['code'], 'SESSION_EXPIRED');
  });

  test('refresh rotates the pair and the old refresh token is single-use',
      () async {
    final session = await login();
    final first = await refresh(session['refreshToken'] as String);
    expect(first.statusCode, 200);
    final rotated = first.body! as Map<String, dynamic>;
    expect(rotated['token'], isNot(session['token']));
    expect((await me(rotated['token'] as String)).statusCode, 200);

    final reused = await refresh(session['refreshToken'] as String);
    expect(reused.statusCode, 401);
    expect((reused.body! as Map)['code'], 'REFRESH_INVALID');
  });

  test('a refresh token expires after its lifetime', () async {
    final session = await login();
    now = now.add(const Duration(days: 7));
    expect((await refresh(session['refreshToken'] as String)).statusCode, 401);
  });

  test('an expired bearer on a read is refused; no bearer stays public',
      () async {
    final session = await login();
    now = now.add(const Duration(minutes: 3));
    final withBearer = await backend.handle(
      method: 'GET',
      path: '/items',
      headers: {'Authorization': 'Bearer ${session['token']}'},
    );
    expect(withBearer.statusCode, 401);
    final anonymous = await backend.handle(method: 'GET', path: '/items');
    expect(anonymous.statusCode, 200);
  });

  test('expireAccessTokens keeps refresh working; expireAllSessions does not',
      () async {
    final session = await login();
    backend.expireAccessTokens();
    expect((await me(session['token'] as String)).statusCode, 401);
    final renewed = await refresh(session['refreshToken'] as String);
    expect(renewed.statusCode, 200);
    final next = renewed.body! as Map<String, dynamic>;
    expect((await me(next['token'] as String)).statusCode, 200);

    backend.expireAllSessions();
    expect((await refresh(next['refreshToken'] as String)).statusCode, 401);
  });

  test('logout with a dead access token is refused', () async {
    final session = await login();
    backend.expireAccessTokens();
    final response = await backend.handle(
      method: 'POST',
      path: '/auth/logout',
      headers: {'Authorization': 'Bearer ${session['token']}'},
    );
    expect(response.statusCode, 401);
  });

  test('a token from a previous app run is still understood', () async {
    final session = await login();
    final restarted = MockBackend(clock: () => now, requireAuth: true);
    final response = await restarted.handle(
      method: 'GET',
      path: '/auth/me',
      headers: {'Authorization': 'Bearer ${session['token']}'},
    );
    expect(response.statusCode, 200);
  });
}
```

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/demo/mock_backend_auth_test.dart`
Expected: FAIL (`refreshToken` missing, `/auth/refresh` 404, no expiry).

- [ ] **Step 3: Implement**

In `lib/demo/mock_backend.dart`:

1. Constructor and fields:

```dart
class MockBackend {
  MockBackend({
    DateTime Function()? clock,
    this.requireAuth = false,
    this.accessTokenLifetime = const Duration(minutes: 2),
    this.refreshTokenLifetime = const Duration(days: 7),
  }) : _clock = clock ?? DateTime.now {
    reset();
  }
  final DateTime Function() _clock;
  final bool requireAuth;
  final Duration accessTokenLifetime;
  final Duration refreshTokenLifetime;
  final Map<String, Map<String, dynamic>> _items = {};
  int _nextId = 4;

  // Demo tokens are self-describing (`<account>.<a|r>.<issuedMillis>.<serial>`)
  // so a session stored on the device survives an app restart even though
  // this backend lives in memory. Never copy this into a real backend.
  int _serial = 0;
  int? _accessRevokedThrough;
  int? _refreshRevokedThrough;
  final Set<String> _usedRefreshTokens = {};
```

2. Helpers (inside the class):

```dart
  /// Dev action: every access token issued so far stops working; refresh
  /// tokens still renew the session.
  void expireAccessTokens() => _accessRevokedThrough = _serial;

  /// Dev action: every token issued so far stops working.
  void expireAllSessions() {
    _accessRevokedThrough = _serial;
    _refreshRevokedThrough = _serial;
  }

  Map<String, dynamic> _issue(String account) {
    final issued = _clock().millisecondsSinceEpoch;
    _serial++;
    return {
      'token': '$account.a.$issued.$_serial',
      'refreshToken': '$account.r.$issued.$_serial',
      'user': _user(account),
    };
  }

  ({String account, DateTime issued, int serial})? _parse(
    String? token,
    String kind,
  ) {
    final parts = token?.split('.');
    if (parts == null || parts.length != 4 || parts[1] != kind) return null;
    final millis = int.tryParse(parts[2]);
    final serial = int.tryParse(parts[3]);
    if (millis == null || serial == null || _user(parts[0]) == null) {
      return null;
    }
    return (
      account: parts[0],
      issued: DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      serial: serial,
    );
  }

  bool _revoked(int serial, int? through) => through != null && serial <= through;

  /// The account behind a live access token, or null.
  String? _accountFor(String? accessToken) {
    final parsed = _parse(accessToken, 'a');
    if (parsed == null) return null;
    if (!_clock().difference(parsed.issued).isNegative &&
        _clock().difference(parsed.issued) >= accessTokenLifetime) {
      return null;
    }
    if (_revoked(parsed.serial, _accessRevokedThrough)) return null;
    return parsed.account;
  }

  Map<String, dynamic>? _user(String? account) => switch (account) {
    'demo-admin' => {
      'id': 'admin',
      'displayName': 'Demo Admin',
      'email': 'admin@example.com',
      'roles': ['items.read', 'items.write'],
    },
    'demo-viewer' => {
      'id': 'viewer',
      'displayName': 'Demo Viewer',
      'email': 'viewer@example.com',
      'roles': ['items.read'],
    },
    _ => null,
  };
```

3. In `handle`, delete the local `user(token)` function and replace the auth section (login through the `requireAuth` block) with:

```dart
    if (path == '/auth/login' && method == 'POST') {
      if (body is! Map<String, dynamic> || body['password'] != 'demo1234') {
        return _error(401, 'INVALID_CREDENTIALS');
      }
      final selected = switch (body['email']) {
        'admin@example.com' => 'demo-admin',
        'viewer@example.com' => 'demo-viewer',
        _ => null,
      };
      if (selected == null) return _error(401, 'INVALID_CREDENTIALS');
      return MockResponse(200, _issue(selected));
    }
    if (path == '/auth/refresh' && method == 'POST') {
      final presented = body is Map<String, dynamic>
          ? body['refreshToken'] as String?
          : null;
      final parsed = _parse(presented, 'r');
      if (parsed == null ||
          _usedRefreshTokens.contains(presented) ||
          _clock().difference(parsed.issued) >= refreshTokenLifetime ||
          _revoked(parsed.serial, _refreshRevokedThrough)) {
        return _error(401, 'REFRESH_INVALID');
      }
      _usedRefreshTokens.add(presented!);
      return MockResponse(200, _issue(parsed.account));
    }
    final account = _accountFor(token);
    if (path == '/auth/me' && method == 'GET') {
      return account == null
          ? _error(401, 'SESSION_EXPIRED')
          : MockResponse(200, _user(account));
    }
    if (path == '/auth/logout' && method == 'POST') {
      return account == null
          ? _error(401, 'SESSION_EXPIRED')
          : const MockResponse(204);
    }
    if (requireAuth) {
      // A request that presents a dead token is refused even on a public
      // read, as real APIs do; one with no token stays public.
      if (token != null && token.isNotEmpty && account == null) {
        return _error(401, 'SESSION_EXPIRED');
      }
      if (method != 'GET') {
        if (account == null) return _error(401, 'UNAUTHORIZED');
        final roles = _user(account)!['roles']! as List<String>;
        if (!roles.contains('items.write')) return _error(403, 'FORBIDDEN');
      }
    }
```

Simplify `_accountFor`'s lifetime check to `if (_clock().difference(parsed.issued) >= accessTokenLifetime) return null;` (the `isNegative` guard is unnecessary; a token cannot be issued in the future on the same clock).

4. Create `lib/demo/mock_backend_provider.dart`:

```dart
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The in-memory demo backend, when the app runs on mocks (bootstrap
/// registers it); otherwise `null`. Used by the dev-only session actions in
/// Settings.
final mockBackendProvider = Provider<MockBackend?>(
  (ref) => getIt.isRegistered<MockBackend>() ? getIt<MockBackend>() : null,
);
```

- [ ] **Step 4: Run the tests**

Run: `flutter test test/demo test/core/network/logging_test.dart test/features/auth`
Expected: PASS (`logging_test` still finds no `demo-admin` in logs; `auth_repository_test` still passes because `markAuthenticated` ignores the extra field until Task 5).

- [ ] **Step 5: Format, analyze, commit**

```bash
dart format lib/demo test/demo
flutter analyze --fatal-infos --fatal-warnings
git add lib/demo test/demo
git commit -m "feat(demo): expiring access tokens and single-use refresh tokens in the mock backend" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Demo auth repository refreshes; composition registers it

**Files:**
- Modify: `lib/features/auth/domain/auth_repository.dart`
- Modify: `lib/features/auth/data/demo_auth_repository.dart`
- Modify: `lib/features/auth/data/auth_providers.dart` (doc comment)
- Create: `lib/app/composition/auth_composition.dart`
- Modify: `lib/bootstrap.dart`
- Modify: `integration_test/bedrock_test.dart` (launch helper only)
- Test: `test/features/auth/auth_repository_test.dart`, `test/app/composition/auth_composition_test.dart` (new)

**Interfaces:**
- Consumes: Task 1 session API; Task 2 `SessionRefresher`, `SessionRefreshBridge`, `isTransientFailure`, `BaseApi.skipRefresh`; Task 3 `buildInterceptors`; Task 4 mock backend.
- Produces:
  - `AuthRepository.loadCurrentUser(): FutureResult<CurrentUser>`
  - `class DemoAuthRepository implements AuthRepository, SessionRefresher`
  - `Future<DemoAuthRepository?> composeAuth({required bool authEnabled, required bool restoreSession, required BaseApi api, required SessionManager session, required SessionRefreshBridge bridge})`
  - In mock mode, `getIt<MockBackend>()` is registered by bootstrap.

- [ ] **Step 1: Write the failing tests**

Replace `test/features/auth/auth_repository_test.dart` with:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _Fixture {
  _Fixture({DateTime? start}) : now = start ?? DateTime.utc(2026, 12, 4, 9) {
    backend = MockBackend(clock: () => now, requireAuth: true);
    adapter = MockDioAdapter(backend);
    session = SessionManager(storage);
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: session,
        bridge: bridge,
        logger: AppLogger(
          talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        enableLogging: false,
      ),
    );
    api = BaseApi(dio);
    repo = DemoAuthRepository(api, session);
    bridge.register(repo);
  }

  DateTime now;
  final storage = MemoryStorage();
  final bridge = SessionRefreshBridge();
  late final MockBackend backend;
  late final MockDioAdapter adapter;
  late final SessionManager session;
  late final BaseApi api;
  late final DemoAuthRepository repo;

  /// A fresh app run over the same device storage and backend.
  DemoAuthRepository relaunch() {
    final restartedSession = SessionManager(storage);
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = adapter;
    final restartedBridge = SessionRefreshBridge();
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: restartedSession,
        bridge: restartedBridge,
        logger: AppLogger(
          talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        enableLogging: false,
      ),
    );
    final restarted = DemoAuthRepository(BaseApi(dio), restartedSession);
    restartedBridge.register(restarted);
    return restarted;
  }
}

void main() {
  test('sign-in stores both tokens; sign-out clears them', () async {
    final f = _Fixture();
    expect((await f.repo.signIn('bad@example.com', 'bad')).isFailure, isTrue);
    final result = await f.repo.signIn('viewer@example.com', 'demo1234');
    expect(result.valueOrNull!.roles, contains('items.read'));
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNotNull);

    await f.repo.signOut();

    expect(f.session.isAuthenticated, isFalse);
    expect(f.storage.values[SecureStorageKeys.sessionToken], isNull);
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNull);
    expect(f.storage.values[SecureStorageKeys.savedPassword], isNull);
  });

  test('refresh() rotates the tokens; the old refresh token is refused',
      () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    final oldRefresh = f.session.refreshToken!;

    await f.repo.refresh();

    expect(f.session.refreshToken, isNot(oldRefresh));
    final reused = await f.api.post<Object?>(
      '/auth/refresh',
      headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
      data: {'refreshToken': oldRefresh},
      parser: (json) => json,
    );
    expect(reused.isFailure, isTrue);
  });

  test('refresh() without a refresh token throws Unauthorized', () async {
    final f = _Fixture();
    await f.session.markAuthenticated(sessionToken: 'demo-admin.a.0.0');
    await expectLater(f.repo.refresh(), throwsA(isA<UnauthorizedException>()));
  });

  test('an expired access token at restore is refreshed transparently',
      () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    f.now = f.now.add(const Duration(hours: 1));

    final restored = await f.relaunch().restore();

    expect(restored.valueOrNull!.email, 'admin@example.com');
  });

  test('a transient failure at restore keeps the session without a user',
      () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    f.adapter.scenario = MockScenario.serverError;
    final restarted = f.relaunch();

    final restored = await restarted.restore();

    expect(restored.isFailure, isTrue);
    expect(f.storage.values[SecureStorageKeys.sessionToken], isNotNull);
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNotNull);
  });

  test('a refused refresh at restore expires the session', () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    f.backend.expireAllSessions();

    final restored = await f.relaunch().restore();

    expect(restored.isFailure, isTrue);
    expect(f.storage.values[SecureStorageKeys.sessionToken], isNull);
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNull);
  });

  test('logout with an expired access token does not refresh', () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    final refreshBefore = f.session.refreshToken;
    f.backend.expireAccessTokens();

    await f.repo.signOut();

    expect(f.session.isAuthenticated, isFalse);
    // The old refresh token was never spent: a refresh would have used it.
    final stillValid = await f.api.post<Object?>(
      '/auth/refresh',
      headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
      data: {'refreshToken': refreshBefore},
      parser: (json) => json,
    );
    expect(stillValid.isSuccess, isTrue);
  });

  test('loadCurrentUser fills the user of a session restored offline',
      () async {
    final f = _Fixture();
    await f.repo.signIn('viewer@example.com', 'demo1234');
    f.adapter.scenario = MockScenario.serverError;
    final restarted = f.relaunch();
    await restarted.restore();
    f.adapter.scenario = MockScenario.normal;

    final loaded = await restarted.loadCurrentUser();

    expect(loaded.valueOrNull!.email, 'viewer@example.com');
  });
}
```

Notes: `MockScenario.serverError` returns 500 for every request (`ServerException`, transient). Remove the unused `restartedSession` lines in "a refused refresh at restore" if the analyzer flags them as confusing — the storage assertions are the real check. If `ServerException` is not what `mapDioException` returns for 500, check `_mapStatus` and use the status that maps to a transient exception.

Create `test/app/composition/auth_composition_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/composition/auth_composition.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyStorage extends SecureStorage {
  @override
  Future<String?> read(String key) async => null;
}

void main() {
  BaseApi api() => BaseApi(Dio());

  test('auth disabled: nothing is built or registered', () async {
    final bridge = SessionRefreshBridge();
    final repo = await composeAuth(
      authEnabled: false,
      restoreSession: true,
      api: api(),
      session: SessionManager(_EmptyStorage()),
      bridge: bridge,
    );
    expect(repo, isNull);
    expect(bridge.current, isNull);
  });

  test('auth enabled: the repository is the registered refresher', () async {
    final bridge = SessionRefreshBridge();
    final session = SessionManager(_EmptyStorage());
    final repo = await composeAuth(
      authEnabled: true,
      restoreSession: true,
      api: api(),
      session: session,
      bridge: bridge,
    );
    expect(bridge.current, same(repo));
    expect(session.status, AuthStatus.unauthenticated);
  });
}
```

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/features/auth test/app/composition/auth_composition_test.dart`
Expected: compile errors (`refresh`, `loadCurrentUser`, `composeAuth`).

- [ ] **Step 3: Interface**

`lib/features/auth/domain/auth_repository.dart`:

```dart
abstract interface class AuthRepository {
  FutureResult<CurrentUser> signIn(String email, String password);

  /// Restores a stored session at startup. A refused session is expired; a
  /// transient failure keeps it with the user unknown (see [loadCurrentUser]).
  FutureResult<CurrentUser?> restore();

  /// Fetches the signed-in user and stores it on the session.
  FutureResult<CurrentUser> loadCurrentUser();

  FutureResult<void> signOut();
}
```

- [ ] **Step 4: Repository**

Replace `lib/features/auth/data/demo_auth_repository.dart` with:

```dart
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';

/// Demonstration contract only. Replace this adapter for your real backend:
/// keep the shape (sign-in stores both tokens, [refresh] renews them with
/// `skipAuth` + `skipRefresh`, [restore] separates refused from transient).
class DemoAuthRepository implements AuthRepository, SessionRefresher {
  DemoAuthRepository(this.api, this.session);
  final BaseApi api;
  final SessionManager session;

  static Map<String, dynamic> get _bare => {
    ...BaseApi.skipAuth,
    ...BaseApi.skipRefresh,
  };

  CurrentUser _user(Json json) => CurrentUser(
    id: json['id']! as String,
    displayName: json['displayName']! as String,
    email: json['email']! as String,
    roles: (json['roles']! as List<dynamic>).cast<String>().toSet(),
  );

  @override
  FutureResult<CurrentUser> signIn(String email, String password) async {
    final result = await api.post(
      '/auth/login',
      headers: _bare,
      data: {'email': email.trim(), 'password': password},
      parser: (json) => json,
    );
    switch (result) {
      case Success(:final value):
        final user = _user(value['user']! as Json);
        await session.markAuthenticated(
          sessionToken: value['token']! as String,
          refreshToken: value['refreshToken'] as String?,
          user: user,
        );
        return Success(user);
      case Failure(:final error):
        return Failure(error);
    }
  }

  @override
  Future<void> refresh() async {
    final refreshToken = session.refreshToken;
    if (refreshToken == null) {
      throw const UnauthorizedException('No refresh token is stored.');
    }
    final result = await api.post(
      '/auth/refresh',
      headers: _bare,
      data: {'refreshToken': refreshToken},
      parser: (json) => json,
    );
    switch (result) {
      case Success(:final value):
        await session.updateTokens(
          sessionToken: value['token']! as String,
          refreshToken: value['refreshToken'] as String?,
        );
      case Failure(:final error):
        throw error;
    }
  }

  @override
  FutureResult<CurrentUser> loadCurrentUser() async {
    final result = await api.get('/auth/me', parser: _user);
    if (result case Success(:final value)) session.setCurrentUser(value);
    return result;
  }

  @override
  FutureResult<CurrentUser?> restore() async {
    await session.restore();
    if (session.sessionToken == null) return const Success(null);
    final result = await loadCurrentUser();
    switch (result) {
      case Success(:final value):
        return Success(value);
      case Failure(:final error):
        // Offline or a server fault says nothing about the session: keep it
        // and let the reconnect loader fill the user later.
        if (!isTransientFailure(error)) await session.expireSession();
        return Failure(error);
    }
  }

  @override
  FutureResult<void> signOut() async {
    final result = await api.post<void>(
      '/auth/logout',
      headers: BaseApi.skipRefresh,
      parser: (_) {},
    );
    await session.signOut();
    return result;
  }
}
```

Check `Result`'s pattern syntax matches the existing file (`Success(:final value)`, `Failure(:final error)`) and that `FutureResult<CurrentUser>` is assignable from `api.get('/auth/me', parser: _user)`.

- [ ] **Step 5: Composition**

Create `lib/app/composition/auth_composition.dart`:

```dart
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';

/// Builds the auth repository when auth is enabled, registers it as the
/// session refresher (before [restoreSession] runs, so an access token that
/// expired while the app was closed is renewed during restore) and restores
/// the stored session.
///
/// Returns `null` with auth disabled: nothing is constructed or registered,
/// and a 401 reaches callers as before. Pass the result to
/// `authRepositoryProvider.overrideWithValue` so the app uses this instance.
Future<DemoAuthRepository?> composeAuth({
  required bool authEnabled,
  required bool restoreSession,
  required BaseApi api,
  required SessionManager session,
  required SessionRefreshBridge bridge,
}) async {
  if (!authEnabled) return null;
  final repository = DemoAuthRepository(api, session);
  bridge.register(repository);
  if (restoreSession) await repository.restore();
  return repository;
}
```

- [ ] **Step 6: Bootstrap**

In `lib/bootstrap.dart`:

Replace the `configureDependencies` call with:

```dart
      final mockBackend = env.apiMode == ApiMode.mock
          ? MockBackend(requireAuth: env.capabilities.auth)
          : null;
      await configureDependencies(
        env,
        adapter: mockBackend == null ? null : MockDioAdapter(mockBackend),
      );
      if (mockBackend != null) getIt.registerSingleton(mockBackend);
```

Replace the `if (env.capabilities.auth && env.apiMode == ApiMode.mock) { ... restore(); }` block with:

```dart
      final auth = await composeAuth(
        authEnabled: env.capabilities.auth,
        restoreSession: env.apiMode == ApiMode.mock,
        api: getIt<BaseApi>(),
        session: getIt<SessionManager>(),
        bridge: getIt<SessionRefreshBridge>(),
      );
```

and the `ProviderScope(` gains:

```dart
          overrides: [
            if (auth != null) authRepositoryProvider.overrideWithValue(auth),
          ],
```

Update imports: drop `demo_auth_repository.dart`, add `app/composition/auth_composition.dart`, `core/session/session_refresher.dart`, `features/auth/data/auth_providers.dart`. Update step 5 of the bootstrap doc comment to: `5. Compose auth (register the session refresher) and restore any persisted session before the first frame.`

In `lib/features/auth/data/auth_providers.dart`, add a doc comment to `authRepositoryProvider`: `/// Overridden in bootstrap with the instance registered as the session refresher; this default serves tests and the catalog.`

- [ ] **Step 7: Integration test launch helper**

In `integration_test/bedrock_test.dart` `launch()`: create the backend once (`final backend = MockBackend(requireAuth: auth);`), pass `MockDioAdapter(backend)` to `configureDependencies`, `getIt.registerSingleton(backend);`, replace the `if (auth) { await DemoAuthRepository(...).restore(); }` block with:

```dart
    final repository = await composeAuth(
      authEnabled: auth,
      restoreSession: auth,
      api: getIt<BaseApi>(),
      session: getIt<SessionManager>(),
      bridge: getIt<SessionRefreshBridge>(),
    );
```

and pump `ProviderScope(overrides: [if (repository != null) authRepositoryProvider.overrideWithValue(repository)], child: const App())`. Fix imports accordingly. (Do not add new flows yet; Task 9.)

- [ ] **Step 8: Run the tests**

Run: `flutter test test/features/auth test/app test/demo test/core`
Expected: PASS. Then `flutter test` — expected: PASS. Fix any other `AuthRepository` implementer (grep `implements AuthRepository`) by adding `loadCurrentUser`.

- [ ] **Step 9: Format, analyze, guards, commit**

```bash
dart format lib test integration_test
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
git add lib test integration_test
git commit -m "feat(auth): demo repository renews sessions; composition registers it as the refresher" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Fill the user after an offline cold start

**Files:**
- Create: `lib/features/auth/data/auth_user_loader.dart`
- Modify: `lib/app/app.dart`
- Modify: `test/support/pump_router.dart`
- Test: `test/features/auth/auth_user_loader_test.dart` (new)

**Interfaces:**
- Consumes: `AuthRepository.loadCurrentUser()` (Task 5), `SessionManager.isAuthenticated/currentUser` (Task 1), `onlineStatusProvider`, `authEnabledProvider` (`lib/app/router/app_router.dart`).
- Produces: `class AuthUserLoader { Future<void> maybeLoad(); }`, `final authUserLoaderProvider = Provider<AuthUserLoader>(...)`; `pumpRouter(..., SessionManager? session)`.

- [ ] **Step 1: Write the failing tests**

Create `test/features/auth/auth_user_loader_test.dart`:

```dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/data/auth_user_loader.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Repo implements AuthRepository {
  _Repo(this.session);
  final SessionManager session;
  int loads = 0;
  Completer<void>? gate;
  static const user = CurrentUser(id: '1', displayName: 'Ana');

  @override
  FutureResult<CurrentUser> loadCurrentUser() async {
    loads++;
    if (gate != null) await gate!.future;
    session.setCurrentUser(user);
    return const Success(user);
  }

  @override
  FutureResult<CurrentUser?> restore() => throw UnimplementedError();
  @override
  FutureResult<CurrentUser> signIn(String e, String p) =>
      throw UnimplementedError();
  @override
  FutureResult<void> signOut() => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionManager session;
  late _Repo repo;
  late StreamController<bool> online;
  late ProviderContainer container;

  setUp(() async {
    session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    // Simulate an offline restore: authenticated, user unknown.
    await session.restore();
    repo = _Repo(session);
    online = StreamController<bool>();
    container = ProviderContainer(
      overrides: [
        sessionManagerProvider.overrideWithValue(session),
        authRepositoryProvider.overrideWithValue(repo),
        onlineStatusProvider.overrideWith((ref) => online.stream),
      ],
    );
    container.read(authUserLoaderProvider);
  });

  tearDown(() async {
    container.dispose();
    await online.close();
  });

  test('loads the user when the connection returns', () async {
    online.add(false);
    await pumpEventQueue();
    online.add(true);
    await pumpEventQueue();

    expect(repo.loads, 1);
    expect(session.currentUser, _Repo.user);
  });

  test('loads the user on app resume', () async {
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.paused,
    );
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await pumpEventQueue();

    expect(repo.loads, 1);
  });

  test('does nothing once the user is known', () async {
    session.setCurrentUser(_Repo.user);
    online
      ..add(false)
      ..add(true);
    await pumpEventQueue();

    expect(repo.loads, 0);
  });

  test('overlapping triggers start one load', () async {
    repo.gate = Completer<void>();
    final loader = container.read(authUserLoaderProvider);
    unawaited(loader.maybeLoad());
    unawaited(loader.maybeLoad());
    repo.gate!.complete();
    await pumpEventQueue();

    expect(repo.loads, 1);
  });
}
```

If `handleAppLifecycleStateChanged` does not trigger `AppLifecycleListener.onResume` from `inactive`/`paused` in this Flutter version, step through `inactive → hidden → paused → hidden → inactive → resumed` the same way.

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/features/auth/auth_user_loader_test.dart`
Expected: compile error, `auth_user_loader.dart` missing.

- [ ] **Step 3: Implement**

Create `lib/features/auth/data/auth_user_loader.dart`:

```dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fills in the signed-in user after a cold start that could not reach the
/// server (the session was kept, the user is unknown).
class AuthUserLoader {
  AuthUserLoader({
    required SessionManager session,
    required AuthRepository repository,
  }) : _session = session,
       _repository = repository;

  final SessionManager _session;
  final AuthRepository _repository;
  bool _loading = false;

  /// Loads the user once if the session is valid and the user is unknown.
  Future<void> maybeLoad() async {
    if (_loading || !_session.isAuthenticated || _session.currentUser != null) {
      return;
    }
    _loading = true;
    try {
      await _repository.loadCurrentUser();
    } finally {
      _loading = false;
    }
  }
}

/// Runs [AuthUserLoader.maybeLoad] when the connection returns and when the
/// app resumes. Watched by the app root only while auth is enabled.
final authUserLoaderProvider = Provider<AuthUserLoader>((ref) {
  final loader = AuthUserLoader(
    session: ref.watch(sessionManagerProvider),
    repository: ref.watch(authRepositoryProvider),
  );
  ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
    if (previous?.value == false && next.value == true) {
      unawaited(loader.maybeLoad());
    }
  });
  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(loader.maybeLoad()),
  );
  ref.onDispose(lifecycle.dispose);
  return loader;
});
```

In `lib/app/app.dart`, at the top of `build`:

```dart
    if (ref.watch(authEnabledProvider)) ref.watch(authUserLoaderProvider);
```

Import `app/router/app_router.dart` if not already imported, and `features/auth/data/auth_user_loader.dart`.

- [ ] **Step 4: Keep router tests working**

In `test/support/pump_router.dart`: add a `SessionManager? session` parameter; build `final sessionManager = session ?? SessionManager(_MockSecureStorage());`; override `sessionManagerProvider` with it; and add

```dart
        authRepositoryProvider.overrideWithValue(
          DemoAuthRepository(BaseApi(dio), sessionManager),
        ),
```

(import `features/auth/data/auth_providers.dart` and `demo_auth_repository.dart`). Document the new parameter in the function's doc comment.

- [ ] **Step 5: Run the tests**

Run: `flutter test test/features/auth test/app`
Expected: PASS. Then `flutter test`.

- [ ] **Step 6: Format, analyze, guards, commit**

```bash
dart format lib test
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
git add lib test
git commit -m "feat(auth): load the signed-in user on reconnect or resume after an offline start" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Expiry UX: redirect from any page, login notice, Settings states, dev actions

**Files:**
- Modify: `lib/app/router/route_policy.dart` (`bedrockRedirect`)
- Modify: `lib/app/router/app_router.dart`
- Modify: `lib/features/auth/presentation/screens/login_screen.dart`
- Modify: `lib/app/screens/settings_screen.dart`
- Modify: `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb` (+ generated)
- Test: `test/app/router/route_policy_test.dart`, `test/app/router/session_expiry_test.dart` (new), `test/features/auth/login_screen_test.dart` (new), `test/app/screens/settings_screen_test.dart` (new)

**Interfaces:**
- Consumes: `SignOutReason`, `acknowledgeSignOutReason()`, `authStatusProvider` (Task 1); `mockBackendProvider` (Task 4); `authEnabledProvider`.
- Produces: `bedrockRedirect({required Uri location, required bool authEnabled, required bool signedIn, required Set<String> permissions, bool sessionExpired = false})`; ARB keys `loginSessionExpired`, `commonDismiss`, `settingsSignedInOffline`, `settingsDevExpireAccess`, `settingsDevExpireSession`.

- [ ] **Step 1: ARB keys**

Add to each ARB (keep the file's existing ordering style; add `@` descriptions in `app_en.arb` as the file does for other keys):

| Key | en | ms | zh |
| --- | --- | --- | --- |
| `loginSessionExpired` | Your session expired. Sign in again to continue. | Sesi anda telah tamat. Log masuk semula untuk meneruskan. | 您的会话已过期。请重新登录以继续。 |
| `commonDismiss` | Dismiss | Tutup | 关闭 |
| `settingsSignedInOffline` | Signed in. Your account details will load when you're back online. | Telah log masuk. Butiran akaun anda akan dimuatkan apabila anda kembali dalam talian. | 已登录。恢复联网后将加载您的账户详情。 |
| `settingsDevExpireAccess` | Dev: expire access token | Dev: tamatkan token akses | 开发:使访问令牌过期 |
| `settingsDevExpireSession` | Dev: expire whole session | Dev: tamatkan seluruh sesi | 开发:使整个会话过期 |

Run: `flutter gen-l10n`.

- [ ] **Step 2: Write the failing tests**

Append to `test/app/router/route_policy_test.dart`: extend the `redirect` helper with `bool sessionExpired = false` passed through, then add inside the `bedrockRedirect` group:

```dart
    test('an expired session goes to login from any page, carrying it', () {
      expect(
        redirect('/home?q=lamp', sessionExpired: true),
        '/login?from=${Uri.encodeComponent('/home?q=lamp')}',
      );
      expect(redirect('/login', sessionExpired: true), isNull);
      expect(redirect('/home', sessionExpired: true, authEnabled: false), isNull);
    });
```

Create `test/app/router/session_expiry_test.dart`:

```dart
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  testWidgets('an expiry on a public page lands on login with the notice',
      (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    final router = await pumpRouter(
      tester,
      '/home?q=lamp',
      authEnabled: true,
      session: session,
    );

    await session.expireSession();
    await tester.pumpAndSettle();

    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/home?q=lamp')}',
    );
    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsOneWidget,
    );
  });

  testWidgets('a manual sign-out stays on a public page and shows no notice',
      (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      session: session,
    );

    await session.signOut();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');

    router.go('/login');
    await tester.pumpAndSettle();
    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsNothing,
    );
  });
}
```

(`currentLocation` is in `test/support/pump_router.dart`.)

Create `test/features/auth/login_screen_test.dart`:

```dart
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  const notice = 'Your session expired. Sign in again to continue.';

  testWidgets('shows the notice once after an expiry, and it can be dismissed',
      (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a');
    await session.expireSession();

    await pumpApp(
      tester,
      const LoginScreen(),
      overrides: [sessionManagerProvider.overrideWithValue(session)],
    );

    expect(find.text(notice), findsOneWidget);
    expect(session.lastSignOutReason, isNull);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text(notice), findsNothing);
  });

  testWidgets('no notice after a manual sign-out', (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a');
    await session.signOut();

    await pumpApp(
      tester,
      const LoginScreen(),
      overrides: [sessionManagerProvider.overrideWithValue(session)],
    );

    expect(find.text(notice), findsNothing);
  });
}
```

Create `test/app/screens/settings_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_app.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  const offline =
      "Signed in. Your account details will load when you're back online.";

  Future<SessionManager> pump(
    WidgetTester tester, {
    CurrentUser? user,
    MockBackend? backend,
    double textScale = 1,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', user: user);
    await pumpApp(
      tester,
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: const SettingsScreen(),
      ),
      surfaceSize: const Size(400, 1200),
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        sessionManagerProvider.overrideWithValue(session),
        authEnabledProvider.overrideWithValue(true),
        mockBackendProvider.overrideWithValue(backend),
      ],
    );
    return session;
  }

  testWidgets('signed in with an unknown user: offline text and Sign out',
      (tester) async {
    await pump(tester, textScale: 2);
    expect(find.text(offline), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed in with a known user: no offline text', (tester) async {
    await pump(
      tester,
      user: const CurrentUser(id: '1', displayName: 'Ana'),
    );
    expect(find.text(offline), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('the dev action expires the backend access tokens',
      (tester) async {
    final backend = MockBackend(requireAuth: true);
    final login = await backend.handle(
      method: 'POST',
      path: '/auth/login',
      body: {'email': 'admin@example.com', 'password': 'demo1234'},
    );
    final token = (login.body! as Map<String, dynamic>)['token'];
    await pump(tester, backend: backend);

    await tester.tap(find.text('Dev: expire access token'));
    await tester.pump();

    final me = await backend.handle(
      method: 'GET',
      path: '/auth/me',
      headers: {'Authorization': 'Bearer $token'},
    );
    expect(me.statusCode, 401);
    expect(find.text('Dev: expire whole session'), findsOneWidget);
  });

  testWidgets('no dev actions without the mock backend', (tester) async {
    await pump(tester);
    expect(find.text('Dev: expire access token'), findsNothing);
  });
}
```

Check that `pump_app.dart`'s `overrides` parameter accepts `mockBackendProvider.overrideWithValue(null)`.

- [ ] **Step 3: Run to see them fail**

Run: `flutter test test/app/router test/features/auth test/app/screens`
Expected: FAIL (no `sessionExpired` parameter, no notice, Settings still keyed on `user == null`).

- [ ] **Step 4: Redirect**

In `lib/app/router/route_policy.dart`, change `bedrockRedirect`:

```dart
/// Where the router sends [location] instead, or `null` to let it through.
///
/// [sessionExpired] is true from the moment the backend refused to renew the
/// session until the login screen has shown its notice: the user is sent to
/// login from any page, so they learn why they were signed out.
String? bedrockRedirect({
  required Uri location,
  required bool authEnabled,
  required bool signedIn,
  required Set<String> permissions,
  bool sessionExpired = false,
}) {
  if (authEnabled && sessionExpired && location.path != Routes.login) {
    return '${Routes.login}?from=${Uri.encodeComponent(location.toString())}';
  }
  final policy = policyFor(location.path);
  if (!authEnabled || policy == null || !policy.requiresAuth) return null;
  if (!signedIn) {
    return '${Routes.login}?from=${Uri.encodeComponent(location.toString())}';
  }
  final permission = policy.permission;
  return permission == null || permissions.contains(permission)
      ? null
      : '/forbidden';
}
```

In `lib/app/router/app_router.dart`, pass:

```dart
        sessionExpired:
            ref.read(sessionManagerProvider).lastSignOutReason ==
            SignOutReason.expired,
```

(import `core/session/session_manager.dart` if not already).

- [ ] **Step 5: Login notice**

In `login_screen.dart`, add a field and `initState`:

```dart
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionManagerProvider);
    _expired = session.lastSignOutReason == SignOutReason.expired;
    // Shown once: clear it so Back does not redirect here again.
    session.acknowledgeSignOutReason();
  }
```

and as the first children of the `ListView`, before `Text(l.authDemoNotice)`:

```dart
            if (_expired) ...[
              AppBanner(
                message: l.loginSessionExpired,
                leading: const AppIcon(AppIcons.lock),
                actions: [
                  AppButton(
                    label: l.commonDismiss,
                    variant: AppButtonVariant.text,
                    onPressed: () => setState(() => _expired = false),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
```

Imports: `core/di/providers.dart`, `core/session/session_manager.dart`, `shared/widgets/app_banner/app_banner.dart`, `shared/widgets/app_icon/app_icon.dart`, `shared/widgets/app_icon/app_icons.dart`. Check `AppButton`'s parameter name for the variant (`variant:`) in `app_button.dart`.

- [ ] **Step 6: Settings**

In `settings_screen.dart`:
- Replace `final user = ref.watch(currentUserProvider);` usage for the sign-in decision with:

```dart
    final user = ref.watch(currentUserProvider);
    final signedIn =
        ref.watch(authStatusProvider) == AuthStatus.authenticated;
    final authEnabled = ref.watch(authEnabledProvider);
    final backend = ref.watch(mockBackendProvider);
```

- Replace the `if (Env.maybeInstance?.capabilities.auth ?? false) ...[ ... ]` block with:

```dart
          if (authEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            if (signedIn && user == null) ...[
              Text(l.settingsSignedInOffline),
              const SizedBox(height: AppSpacing.md),
            ],
            AppButton(
              label: signedIn ? l.logout : l.loginSignIn,
              onPressed: () async {
                if (signedIn) {
                  await ref.read(authRepositoryProvider).signOut();
                } else {
                  await context.push<void>(Routes.login);
                }
              },
            ),
            if (backend != null && signedIn) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l.settingsDevExpireAccess,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAccessTokens,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: l.settingsDevExpireSession,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAllSessions,
              ),
            ],
          ],
```

Imports: `app/router/app_router.dart` (for `authEnabledProvider`), `core/session/auth_status_provider.dart`, `core/session/session_manager.dart`, `demo/mock_backend_provider.dart`; drop `core/config/env.dart` if now unused. `lib/app` may import `lib/demo` (only `lib/core` may not) — confirm with `dart run tool/check_architecture.dart`.

- [ ] **Step 7: Run the tests**

Run: `flutter test test/app test/features`
Expected: PASS. Then `flutter test`. The unused-ARB-key test must pass (all five keys are used).

- [ ] **Step 8: Format, analyze, guards, commit**

```bash
dart format lib test
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
git add lib test
git commit -m "feat(auth): send an expired session to login with a notice; Settings knows signed-in without a user" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: OpenAPI contract and generated client

**Files:**
- Modify: `openapi/openapi.yaml`
- Regenerated: `packages/bedrock_api/**`
- Test: `test/core/network/generated_client_test.dart`

**Interfaces:**
- Consumes: Task 4 mock backend, Task 3 `buildInterceptors`, Task 5 repository.
- Produces: generated `AuthApi.refreshSession(refreshRequest: RefreshRequest)`, `DemoSession.refreshToken`.

- [ ] **Step 1: Edit the spec** (the file is JSON despite the `.yaml` extension; keep its 2-space formatting)

Add after the `"/auth/logout"` path object (mind the comma):

```json
    "/auth/refresh": {
      "post": {
        "tags": [
          "Auth"
        ],
        "operationId": "refreshSession",
        "requestBody": {
          "required": true,
          "content": {
            "application/json": {
              "schema": {
                "$ref": "#/components/schemas/RefreshRequest"
              }
            }
          }
        },
        "responses": {
          "200": {
            "description": "Success",
            "content": {
              "application/json": {
                "schema": {
                  "$ref": "#/components/schemas/DemoSession"
                }
              }
            }
          },
          "401": {
            "description": "Refresh token invalid, used or expired",
            "content": {
              "application/json": {
                "schema": {
                  "$ref": "#/components/schemas/ApiError"
                }
              }
            }
          }
        }
      }
    }
```

In `components.schemas`, change `DemoSession` to require and declare `refreshToken`:

```json
      "DemoSession": {
        "type": "object",
        "required": [
          "token",
          "refreshToken",
          "user"
        ],
        "properties": {
          "token": {
            "type": "string"
          },
          "refreshToken": {
            "type": "string"
          },
          "user": {
            "$ref": "#/components/schemas/DemoUser"
          }
        }
      },
      "RefreshRequest": {
        "type": "object",
        "required": [
          "refreshToken"
        ],
        "properties": {
          "refreshToken": {
            "type": "string"
          }
        }
      }
```

- [ ] **Step 2: Regenerate**

Run: `dart run tool/api_codegen.dart`
Expected: completes; `git status` shows changes under `packages/bedrock_api/` (new `refresh_request.dart` model and its `.g.dart`, `auth_api.dart`, `demo_session.dart` and `.g.dart`, `serializers`/barrel exports as the generator emits). It downloads the pinned generator jar on first run if not cached (checksum-verified by the tool). Then run `dart run tool/api_codegen.dart --check` — expected: no differences.

- [ ] **Step 3: Write the failing test**

Append to `test/core/network/generated_client_test.dart`:

```dart
  test('a generated-client 401 is refreshed and replayed on the shared Dio',
      () async {
    var now = DateTime.utc(2026, 12, 4, 9);
    final storage = _MemoryStorage();
    final session = SessionManager(storage);
    final bridge = SessionRefreshBridge();
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(
        MockBackend(clock: () => now, requireAuth: true),
      );
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: session,
        bridge: bridge,
        logger: AppLogger(
          talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        enableLogging: false,
      ),
    );
    final repo = DemoAuthRepository(BaseApi(dio), session);
    bridge.register(repo);
    await repo.signIn('admin@example.com', 'demo1234');
    now = now.add(const Duration(minutes: 5));

    final me = await BedrockApi(dio: dio, interceptors: [])
        .getAuthApi()
        .currentUser();

    expect(me.data!.email, 'admin@example.com');
  });
```

with a local `_MemoryStorage` (same as Task 3's) and imports for `AppLogger`, `buildInterceptors`, `BaseApi`, `SessionManager`, `SessionRefreshBridge`, `SecureStorage`, `DemoAuthRepository`, `talker_flutter`. `var now` is captured by the clock closure, so reassigning it moves the backend's clock.

- [ ] **Step 4: Run**

Run: `flutter test test/core/network/generated_client_test.dart`
Expected: PASS (it may already pass before regeneration, since `currentUser` exists; the regeneration is still required for the contract). Then `flutter test`.

- [ ] **Step 5: Commit**

```bash
dart format test/core/network
flutter analyze --fatal-infos --fatal-warnings
git add openapi/openapi.yaml packages/bedrock_api test/core/network/generated_client_test.dart
git commit -m "feat(api): /auth/refresh and refreshToken in the OpenAPI contract; regenerate bedrock_api" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Native flows for refresh and expiry

**Files:**
- Modify: `integration_test/bedrock_test.dart`

- [ ] **Step 1: Add the flows**

Add two `testWidgets` after the existing auth flow, reusing `launch` and `tap`:

```dart
  testWidgets('an expired access token is renewed without leaving the page', (
    tester,
  ) async {
    await launch(tester, auth: true);
    await tap(tester, find.text('New item'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));
    expect(find.text('Save'), findsOneWidget);

    getIt<MockBackend>().expireAccessTokens();
    await tester.enterText(find.byType(TextFormField).first, 'Renewed lamp');
    await tap(tester, find.text('Save'));

    expect(find.text('Sign in'), findsNothing);
    expect(find.text('Renewed lamp'), findsWidgets);
  });

  testWidgets('a refused renewal lands on login with the notice', (
    tester,
  ) async {
    await launch(tester, auth: true);
    await tap(tester, find.text('New item'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));

    getIt<MockBackend>().expireAllSessions();
    await tester.enterText(find.byType(TextFormField).first, 'Never saved');
    await tap(tester, find.text('Save'));

    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsOneWidget,
    );
  });
```

Check the item form's field order (the first `TextFormField` is the name) in `item_form_screen.dart` and adjust the finders if needed.

- [ ] **Step 2: Run on a device or emulator**

Run: `flutter devices`, then `flutter test integration_test/bedrock_test.dart -d <device>`.
Expected: all flows pass. If no Android emulator or iOS simulator is available, do not claim this step: record "integration flows written, not run: no device" for the final report and continue.

- [ ] **Step 3: Commit**

```bash
dart format integration_test
flutter analyze --fatal-infos --fatal-warnings
git add integration_test
git commit -m "test(integration): renew an expired access token; land on login when renewal is refused" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Docs, rulebook, changelog, roadmap, full verification

**Files:**
- Modify: `docs/authentication.md`, `docs/security.md:35`, `docs/local-persistence.md`, `docs/error-handling-and-logging.md`, `docs/rules/architecture.md`, `docs/testing.md` (only if Task 0 showed the goldens pass on 3.44.6), `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: Guides**

- `docs/authentication.md`: replace the sentence starting "Configure bearer/refresh behavior for your backend…" with a "Session refresh" section: the flow (one shared refresh, epoch, one replay), the `SessionRefresher` contract and that its requests pass `BaseApi.skipAuth` + `BaseApi.skipRefresh`, transient vs refused failures, the offline cold start (session kept, user loaded on reconnect/resume), the expired notice, the dev expire actions on mocks, and "to adopt your backend, implement `SessionRefresher` in your auth repository and register it in `composeAuth`".
- `docs/security.md:35`: replace "Token refresh on 401 is not built in: `auth_interceptor.dart` is the documented extension point." with "Token refresh on 401 is built in (`SessionRefreshInterceptor`, see [authentication](authentication.md)); refresh tokens are stored in secure storage and never logged."
- `docs/local-persistence.md`: say secure storage holds the access token and, when issued, the refresh token (`SecureStorageKeys.refreshToken`); both are cleared on sign-out and expiry.
- `docs/error-handling-and-logging.md`: add the three refresh log lines (debug retry, warn refresh failed with error type/code, warn still unauthorised) and that tokens, bodies and query strings are never logged; note `ErrorInterceptor` keeps an `AppException` already attached.

- [ ] **Step 2: Rulebook**

Append to `docs/rules/architecture.md`:

````markdown
## Auth calls skip the refresh flow

Sign-in, sign-out and a `SessionRefresher`'s own requests pass `BaseApi.skipRefresh` (and `BaseApi.skipAuth` where no bearer token should be sent). Otherwise a 401 from the refresh call waits for itself, and a failed sign-out triggers a refresh.

Incorrect:

```dart
await api.post('/auth/refresh', data: {'refreshToken': token}, parser: parse);
```

Correct:

```dart
await api.post(
  '/auth/refresh',
  headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
  data: {'refreshToken': token},
  parser: parse,
);
```

**Convention:** checked in review.
````

Run: `dart run tool/check_rulebook.dart` and `flutter test test/tool/docs_rulebook_test.dart`. Expected: clean / PASS.

- [ ] **Step 3: Goldens note**

If Task 0 showed both `AppEmptyState` goldens passing on Flutter 3.44.6 on Windows, update `docs/testing.md`'s Goldens paragraph: replace "Wrapped text does not: the `AppEmptyState` images, taken from CI, fail on Windows with Flutter 3.41.6 (0.96 %)." with "On Flutter 3.41.6 the wrapped-text `AppEmptyState` images differed by 0.96 %; on 3.44.6 they pass on Windows too, so the difference was the Flutter version." If they still fail, leave the paragraph and record "still fails on 3.44.6: the difference is the OS" in the roadmap carry-forward instead.

- [ ] **Step 4: CHANGELOG**

Add at the top (date heading in Kuala Lumpur time, matching the file's style):

```markdown
## 2026-12-DD — Token refresh

- A 401 renews the session once and replays the request (`SessionRefreshInterceptor`): concurrent 401s share one refresh, a request sent before the latest refresh is replayed without refreshing again, and a request still unauthorised after its replay expires the session. Uploads (`FormData`) are replayed with a clone; stream bodies are not replayed.
- A refresh that fails offline, on a timeout or a 5xx keeps the session; a refused refresh signs out and the user lands on login, from any page, with a localized "session expired" notice and returns to the same page after signing in.
- Opening the app offline keeps the session; the user is loaded when the connection returns or the app resumes. Settings shows a signed-in state without account details meanwhile.
- `SessionManager` stores a refresh token (`SecureStorageKeys.refreshToken`) and gains `updateTokens`, `setCurrentUser`, `expireSession`, `lastSignOutReason`. `BaseApi.skipRefresh` marks requests that must not refresh. `ErrorInterceptor` keeps an `AppException` already on the error.
- Demo: access tokens expire after 2 minutes, refresh tokens are single-use and last 7 days, `POST /auth/refresh` is in the OpenAPI contract and `bedrock_api` is regenerated. Settings has dev-only "expire access token" / "expire whole session" actions on mocks.
- Breaking for custom code: `AuthRepository` gains `loadCurrentUser()`; `buildDio` requires `bridge:`; `bedrockRedirect` takes `sessionExpired:`; bootstrap builds the auth repository through `composeAuth` and overrides `authRepositoryProvider` with it.
```

Replace `DD` with the actual date (`TZ=Asia/Kuala_Lumpur date +%d`).

- [ ] **Step 5: Roadmap**

In `docs/superpowers/2026-12-01-react-gap-roadmap.md`: set the status line to sub-project 5 done on branch (PR pending); set row 5's Plan link to `[plan](plans/2026-12-04-token-refresh.md)`, status "Done on branch (PR pending)" and Done-on date; add a "Sub-project 5" carry-forward entry: the interceptor order, `SessionRefresher`/`composeAuth` as the adoption point, demo token shape is demo-only, the goldens result from Task 0, deferred items (proactive refresh, refresh-token reuse detection, cookie sessions, background-isolate token sharing), and anything Task 9 could not run.

- [ ] **Step 6: Full verification**

Run, and record each result for the report:

```bash
dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver
flutter analyze --fatal-infos --fatal-warnings
flutter test
dart run tool/check_architecture.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
dart run tool/check_native_config.dart
dart run tool/check_rulebook.dart
dart run tool/api_codegen.dart --check
flutter gen-l10n && git status --short
dart run tool/check_coverage.dart --min 75
```

Expected: all clean; `git status` shows no generated drift; coverage ≥ 75 %. `check_coverage` needs `flutter test --coverage` first — run that instead of plain `flutter test` if the tool says so.

- [ ] **Step 7: Commit and report**

```bash
git add docs CHANGELOG.md
git commit -m "docs: token refresh guides, rule, changelog and roadmap" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Report to the owner: test count, coverage, each guard's result, the goldens finding, the integration-test result (or that it was not run and why). Ask for the go-ahead to push `feat/token-refresh` and open a PR. **Do not push without it.**
