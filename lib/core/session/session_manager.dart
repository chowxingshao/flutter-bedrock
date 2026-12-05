import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';

/// High-level authentication state of the app.
enum AuthStatus {
  /// Startup state before [SessionManager.restore] has run.
  unknown,

  /// A valid session is present.
  authenticated,

  /// No session — the user must sign in.
  unauthenticated,
}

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
  int _generation = 0;
  final List<Future<void> Function(SignOutReason)> _endHooks = [];

  AuthStatus get status => _status;

  /// Identifies the current session: it changes on every sign-in and every
  /// sign-out or expiry. Capture it before starting work for a session (a
  /// refresh, a request) and compare it afterwards: a different value means
  /// the work belongs to an earlier session and must not touch this one.
  int get generation => _generation;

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
    _generation++;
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
  /// [currentUser] and does not notify.
  ///
  /// [generation] is the [generation] captured before the refresh started.
  /// Does nothing unless authenticated and still in that session, so a
  /// sign-out (or a sign-out and a new sign-in) that lands during a refresh is
  /// not undone and another account's tokens are never overwritten.
  Future<void> updateTokens({
    required int generation,
    required String sessionToken,
    String? refreshToken,
  }) async {
    if (!isAuthenticated || generation != _generation) return;
    _sessionToken = sessionToken;
    if (refreshToken != null) _refreshToken = refreshToken;
    await _secureStorage.write(SecureStorageKeys.sessionToken, sessionToken);
    if (refreshToken != null) {
      await _secureStorage.write(SecureStorageKeys.refreshToken, refreshToken);
    }
    // The session may have ended (or another begun) while the writes were
    // pending; make sure they did not overwrite what it stored.
    if (generation != _generation) await _persistCurrentTokens();
  }

  /// Fills in the user once it is known (for example after reconnecting).
  /// Does nothing unless authenticated.
  void setCurrentUser(CurrentUser user) {
    if (!isAuthenticated) return;
    _currentUser = user;
    notifyListeners();
  }

  /// Re-reads the persisted tokens into memory (after resume, in case a
  /// background isolate rotated them). Doesn't change [status]. Keeps memory
  /// as it is when the session or its tokens changed while reading (a refresh
  /// landed meanwhile), so a rotation is never undone.
  ///
  /// Does nothing unless authenticated when it starts: while a sign-out is
  /// running, storage still holds the old tokens (they are deleted after the
  /// session-end hooks), and reading them back would let requests carry the
  /// previous account's token while signed out.
  Future<void> reload() async {
    if (!isAuthenticated) return;
    final generation = _generation;
    final sessionBefore = _sessionToken;
    final refreshBefore = _refreshToken;
    final token = await _secureStorage.read(SecureStorageKeys.sessionToken);
    final refresh = await _secureStorage.read(SecureStorageKeys.refreshToken);
    if (generation != _generation ||
        sessionBefore != _sessionToken ||
        refreshBefore != _refreshToken) {
      return;
    }
    if (token != null) _sessionToken = token;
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

  /// Runs [hook] every time a session ends (sign-out or expiry), after memory
  /// is cleared, before the stored tokens are deleted and before listeners
  /// (the router) hear about it, so work such as wiping cached user data
  /// finishes before the next screen or sign-in. A hook that throws is ignored
  /// here: log inside the hook. Returns a callback that unregisters it.
  VoidCallback addSessionEndHook(Future<void> Function(SignOutReason) hook) {
    _endHooks.add(hook);
    return () => _endHooks.remove(hook);
  }

  Future<void> _end(SignOutReason reason) async {
    _generation++;
    _sessionToken = null;
    _refreshToken = null;
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _lastSignOutReason = reason;
    try {
      // Hooks run before the tokens are deleted: a hook may persist a marker
      // (the database wipe flag), and an app killed between the two steps must
      // still find the token and the marker so the next launch finishes the
      // wipe.
      for (final hook in List.of(_endHooks)) {
        try {
          await hook(reason);
        } on Object {
          // A hook logs its own failure; it must never block the sign-out.
        }
      }
      await _deleteTokens();
      await _secureStorage.delete(SecureStorageKeys.savedPassword);
      await _secureStorage.delete(SecureStorageKeys.savedEmail);
    } finally {
      // Memory already says signed out: listeners (the router) must hear it
      // even when storage fails.
      notifyListeners();
    }
  }

  Future<void> _deleteTokens() async {
    await _secureStorage.delete(SecureStorageKeys.sessionToken);
    await _secureStorage.delete(SecureStorageKeys.refreshToken);
  }

  /// Writes the in-memory session back to storage (or clears it when signed
  /// out), after a stale write may have overwritten it.
  Future<void> _persistCurrentTokens() async {
    final token = _sessionToken;
    if (!isAuthenticated || token == null) {
      await _deleteTokens();
      return;
    }
    final refresh = _refreshToken;
    await _secureStorage.write(SecureStorageKeys.sessionToken, token);
    if (refresh == null) {
      await _secureStorage.delete(SecureStorageKeys.refreshToken);
    } else {
      await _secureStorage.write(SecureStorageKeys.refreshToken, refresh);
    }
  }
}
