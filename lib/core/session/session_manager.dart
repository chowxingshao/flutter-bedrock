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
