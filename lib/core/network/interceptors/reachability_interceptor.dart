import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';

/// Failures that say nothing answered: the request never got a reply. A
/// certificate pin mismatch is not one: something answered on that host.
bool isConnectionFailure(DioException error) =>
    error.error is! CertificatePinMismatch &&
    switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => true,
      _ => false,
    };

/// Tells the reachability check what real requests saw: any reply (even an
/// error status) means reachable; a connection failure asks for a probe.
/// First in the main Dio's chain, so it sees the raw [DioException].
class ReachabilityInterceptor extends Interceptor {
  ReachabilityInterceptor(this._reporter);

  final ReachabilityReporter _reporter;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _reporter.reportSuccess();
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response != null) {
      _reporter.reportSuccess();
    } else if (isConnectionFailure(err)) {
      unawaited(_reporter.checkNow());
    }
    handler.next(err);
  }
}
