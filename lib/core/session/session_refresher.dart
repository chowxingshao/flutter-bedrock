import 'package:dio/dio.dart';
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
// A single method is the contract: the bridge and the refresh interceptor
// depend on this shape, so it stays an interface rather than a function type.
// ignore: one_member_abstracts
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
/// connection dropped before any response, a timeout, a cancellation, a
/// server fault, or a 408/429 ("try again later"). A refresh that fails this
/// way keeps the session; any other failure (the server answered with another
/// 4xx, or something unrecognised) expires it. A certificate pin failure also
/// keeps the session: the network, not the account, is the problem.
bool isTransientFailure(AppException error) {
  if (error is NetworkException ||
      error is CertificatePinningException ||
      error is TimeoutException ||
      error is CancelledException ||
      error is ServerException ||
      error is MaintenanceException) {
    return true;
  }
  final cause = error.cause;
  if (cause is! DioException) return false;
  final response = cause.response;
  if (response == null) return error is UnknownException;
  return _retryLaterStatuses.contains(response.statusCode);
}

/// Request Timeout and Too Many Requests: the server asks to try again.
const _retryLaterStatuses = {408, 429};
