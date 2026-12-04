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
      await _expire();
      handler.next(err);
      return;
    }

    final sentAt = options.extra[epochExtra] as int? ?? _epoch;
    // Wait for a refresh already running (even for a stale request, whose
    // replay would otherwise race it); start one only for a current request.
    if (_inFlight != null || sentAt >= _epoch) {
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
          await _expire();
          handler.next(err);
        }
        return;
        // A refresher that throws something else has a bug: fail safe by
        // expiring, so it cannot keep the app retrying.
        // ignore: avoid_catches_without_on_clauses
      } catch (refreshError, stackTrace) {
        _logger?.error(
          'HTTP session refresher threw a non-AppException',
          stackTrace: stackTrace,
          context: {
            ..._context(options),
            'refreshError': refreshError.runtimeType.toString(),
          },
        );
        await _expire();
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

  /// Expires the session; a storage failure is logged (type only) and
  /// swallowed so the request's handler is always completed.
  Future<void> _expire() async {
    try {
      await _session.expireSession();
      // A failing delete must not leave the handler uncompleted.
      // ignore: avoid_catches_without_on_clauses
    } catch (e) {
      _logger?.warning(
        'HTTP session expiry failed',
        context: {'error': e.runtimeType.toString()},
      );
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
