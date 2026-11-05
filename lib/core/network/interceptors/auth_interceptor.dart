import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:dio/dio.dart';

/// Attaches the bearer token to outgoing requests when a session exists.
///
/// This is deliberately thin: it injects `Authorization: Bearer <sessionToken>`
/// and nothing else. **401-refresh is a documented extension point** — this
/// template makes no assumption about your backend's refresh shape (some
/// APIs use a rotating refresh token, some a cookie, some nothing at all). To
/// add refresh-on-401:
///
/// 1. Extend [SessionManager] to also hold a refresh token / expiry.
/// 2. Turn this into a `QueuedInterceptor` and add an `onError` override that,
///    on a 401 (and only once per request — guard with a
///    `requestOptions.extra` flag), calls your refresh endpoint via a bare
///    `Dio` client (so it doesn't recurse through this interceptor), updates
///    the session, and replays the original request.
/// 3. On a refresh *failure*, clear the session (`sessionManager.signOut()`)
///    so the router redirects to login.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required SessionManager sessionManager})
    : _session = sessionManager;

  final SessionManager _session;

  /// Header flag marking a request that should skip auth (e.g. login).
  static const skipAuthHeader = 'x-skip-auth';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.headers.remove(skipAuthHeader) == null) {
      final token = _session.sessionToken;
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }
}
