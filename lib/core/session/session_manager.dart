import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter/foundation.dart';

/// High-level authentication state of the app.
enum AuthStatus {
  /// Startup state before [SessionManager.restore] has run.
  unknown,

  /// A valid session is present.
  authenticated,

  /// No session — the user must sign in.
  unauthenticated,
}

/// Single source of truth for the user's authentication state.
///
/// - Persists an **opaque** [sessionToken] in [SecureStorage] and caches it in
///   memory for fast, synchronous access by the auth interceptor. This
///   template makes no assumption about your backend's token shape (a bearer
///   JWT, an opaque session id, a cookie mirror, …) — store whatever string
///   your backend gives you back on sign-in, and extend this class if you
///   need a refresh token / expiry / rotation on top of it.
/// - Also holds an optional in-app [CurrentUser] — this template has no
///   backend "me" endpoint, so [currentUser] is only populated from what's
///   passed to [markAuthenticated] and is **not** persisted across restarts;
///   map your backend's user payload into a [CurrentUser] once you have one.
/// - Extends [ChangeNotifier] so it can be used directly as GoRouter's
///   `refreshListenable`, driving auth-based redirects.
///
/// This template ships **no auth repository** — the login/forgot-password/
/// otp/reset-password screens are UI scaffolding only. The login screen calls
/// [markAuthenticated] directly with a placeholder [CurrentUser] so the guard
/// flow (splash → login → shell) runs end-to-end without a backend.
class SessionManager extends ChangeNotifier {
  SessionManager(this._secureStorage);

  final SecureStorage _secureStorage;

  AuthStatus _status = AuthStatus.unknown;
  String? _sessionToken;
  CurrentUser? _currentUser;

  AuthStatus get status => _status;
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// Cached, opaque session token for synchronous reads (e.g. the auth
  /// interceptor). Shape is entirely up to your backend.
  String? get sessionToken => _sessionToken;

  /// The signed-in user, if any. Only ever set in-memory via
  /// [markAuthenticated] — this template has no "me" endpoint to restore it
  /// from on a cold start.
  CurrentUser? get currentUser => _currentUser;

  /// Loads any persisted session into memory. Call once during bootstrap.
  ///
  /// When a token exists, the app auto-signs-in straight to [authenticated]
  /// (and the router redirects home); otherwise it's [unauthenticated]. Note
  /// [currentUser] stays `null` after a restore — see the class doc.
  Future<void> restore() async {
    _sessionToken = await _secureStorage.read(SecureStorageKeys.sessionToken);
    _status = _sessionToken == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    notifyListeners();
  }

  /// Persists a new session and flips status to authenticated.
  ///
  /// [sessionToken] is opaque to this class — pass whatever your backend
  /// returns on successful sign-in (a bearer token, a session id, …).
  /// [user] is optional in-app identity, kept in memory only.
  Future<void> markAuthenticated({
    required String sessionToken,
    CurrentUser? user,
  }) async {
    _sessionToken = sessionToken;
    _currentUser = user;
    await _secureStorage.write(SecureStorageKeys.sessionToken, sessionToken);
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  /// Re-reads the persisted token into memory. Useful after the app resumes,
  /// in case something outside the widget tree (e.g. a background isolate)
  /// changed it. Doesn't change [status].
  Future<void> reload() async {
    final token = await _secureStorage.read(SecureStorageKeys.sessionToken);
    if (token != null) _sessionToken = token;
  }

  /// Clears the session (sign-out) and notifies listeners.
  ///
  /// Only the session token + in-memory user are cleared — remembered
  /// credentials (see `CredentialStore`) survive, so biometric quick-login
  /// still works after signing out.
  Future<void> signOut() async {
    _sessionToken = null;
    _currentUser = null;
    await _secureStorage.delete(SecureStorageKeys.sessionToken);
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
