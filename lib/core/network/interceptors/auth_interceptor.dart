import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';

/// Attaches the bearer token to outgoing requests when a session exists.
///
/// This is deliberately thin: it injects `Authorization: Bearer <sessionToken>`
/// and nothing else. It may run more than once per request (retries replay
/// the same options), so flags in `extra` keep it idempotent. **401-refresh is a documented extension point** — this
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

  /// `extra` flag remembering that the request skips auth (the header is
  /// consumed on the first pass).
  static const skipAuthExtra = 'bedrock.skipAuth';

  /// `extra` flag remembering that this interceptor attached `Authorization`.
  static const authAttachedExtra = 'bedrock.authAttached';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final skip =
        options.headers.remove(skipAuthHeader) != null ||
        options.extra[skipAuthExtra] == true;
    if (skip) {
      options.extra[skipAuthExtra] = true;
    } else {
      final token = _session.sessionToken;
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
        options.extra[authAttachedExtra] = true;
      } else if (options.extra[authAttachedExtra] == true) {
        options.headers.remove('Authorization');
        options.extra.remove(authAttachedExtra);
      }
    }
    handler.next(options);
  }
}
