import 'dart:io' show HttpDate, HttpException;
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';

/// When and how long the [RetryInterceptor] waits.
class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 4),
    this.retryStatuses = const {502, 503, 504},
    this.defaultMethods = const {'GET', 'HEAD'},
  });

  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;
  final Set<int> retryStatuses;

  /// Methods retried without opting in. Anything else needs `retry: true`.
  final Set<String> defaultMethods;

  /// Delay before retry [retry] (0-based): `min(maxDelay, baseDelay × 2ⁿ)`
  /// scaled by a jitter factor in [0.5, 1.0] from [random] in [0, 1).
  Duration backoff(int retry, double random) {
    final exponential = baseDelay * pow(2, retry);
    final capped = exponential > maxDelay ? maxDelay : exponential;
    return capped * (0.5 + random * 0.5);
  }
}

/// Retries safe requests that failed for transient reasons.
///
/// * Failures: connection errors, connect/send/receive timeouts, and
///   responses with a status in [RetryPolicy.retryStatuses]. Nothing else.
/// * Requests: [RetryPolicy.defaultMethods] (GET, HEAD) unless the request
///   sets [retryKey] in `Options.extra` (`BaseApi`'s `retry:` parameter);
///   never `FormData` bodies or `ResponseType.stream` (SSE).
/// * Waits [RetryPolicy.backoff], or a `Retry-After` header within
///   [RetryPolicy.maxDelay]; a longer `Retry-After` gives up at once.
/// * Fails fast while [isOnline] reports offline, and stops if the request
///   was cancelled during the wait.
///
/// Sits after `AuthInterceptor` and before `ErrorInterceptor`: a retry goes
/// through [Dio.fetch], so the current token is attached again.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    RetryPolicy policy = const RetryPolicy(),
    Future<bool> Function()? isOnline,
    Future<void> Function(Duration)? delay,
    Random? random,
  }) : _dio = dio,
       _policy = policy,
       _isOnline = isOnline ?? _alwaysOnline,
       _delay = delay ?? Future<void>.delayed,
       _random = random ?? Random();

  static const String retryKey = 'bedrock.retry';
  static const String attemptKey = 'bedrock.retryAttempt';

  /// `Options.extra` for a per-request override; `null` follows the policy.
  // The positional bool is part of the public signature.
  // ignore: avoid_positional_boolean_parameters
  static Map<String, dynamic>? extraFor(bool? retry) =>
      retry == null ? null : {retryKey: retry};

  static Future<bool> _alwaysOnline() async => true;

  final Dio _dio;
  final RetryPolicy _policy;
  final Future<bool> Function() _isOnline;
  final Future<void> Function(Duration) _delay;
  final Random _random;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = options.extra[attemptKey] as int? ?? 0;
    if (attempt >= _policy.maxRetries ||
        !_isRetryableRequest(options) ||
        !_isRetryableFailure(err)) {
      handler.next(err);
      return;
    }

    final wait = _waitFor(err, attempt);
    if (wait == null || !await _safeIsOnline()) {
      handler.next(err);
      return;
    }

    await _delay(wait);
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

    options.extra[attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      // The nested chain already ran ErrorInterceptor and logging for this
      // failure; reject so the outer levels don't map and log it again.
      handler.reject(e);
    }
  }

  bool _isRetryableRequest(RequestOptions options) {
    if (options.data is FormData) return false;
    if (options.responseType == ResponseType.stream) return false;
    final override = options.extra[retryKey];
    if (override is bool) return override;
    return _policy.defaultMethods.contains(options.method.toUpperCase());
  }

  bool _isRetryableFailure(DioException err) =>
      err.error is! CertificatePinMismatch &&
      switch (err.type) {
        DioExceptionType.connectionError ||
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => true,
        DioExceptionType.badResponse => _policy.retryStatuses.contains(
          err.response?.statusCode,
        ),
        _ => false,
      };

  /// The wait before the next attempt, or `null` to stop retrying.
  Duration? _waitFor(DioException err, int attempt) {
    final header = err.response?.headers.value('retry-after');
    if (header != null) {
      final retryAfter = _parseRetryAfter(header.trim());
      if (retryAfter != null) {
        return retryAfter > _policy.maxDelay ? null : retryAfter;
      }
    }
    return _policy.backoff(attempt, _random.nextDouble());
  }

  static Duration? _parseRetryAfter(String value) {
    final seconds = int.tryParse(value);
    if (seconds != null) return Duration(seconds: min(86400, max(0, seconds)));
    try {
      final until = HttpDate.parse(value).difference(DateTime.now());
      return until.isNegative ? Duration.zero : until;
    } on FormatException {
      return null;
    } on HttpException {
      return null;
    }
  }

  Future<bool> _safeIsOnline() async {
    try {
      return await _isOnline();
    } on Object {
      return true;
    }
  }
}
