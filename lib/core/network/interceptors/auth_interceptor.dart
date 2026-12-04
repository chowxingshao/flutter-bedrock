import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';

/// Attaches the bearer token to outgoing requests when a session exists.
///
/// This is deliberately thin: it injects `Authorization: Bearer <sessionToken>`
/// and nothing else. It may run more than once per request (retries and
/// refresh replays reuse the same options), so flags in `extra` keep it
/// idempotent. Renewing the session on a 401 is `SessionRefreshInterceptor`'s
/// job.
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
