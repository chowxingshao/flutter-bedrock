import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/logging_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/session_refresh_interceptor.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';

/// The app's interceptors, in order:
/// 0. [ReachabilityInterceptor] (when [reachability] is set) comes first so
///    it sees raw `DioException`s.
/// 1. [AuthInterceptor] - injects the bearer token.
/// 2. [SessionRefreshInterceptor] - on a 401, renews the session once and
///    replays the request (needs the raw 401, so before error mapping).
/// 3. [RetryInterceptor] - retries transient failures of safe requests; a
///    retry re-enters the chain, so the current token is attached again.
/// 4. [ErrorInterceptor] - normalises [DioException] into typed AppExceptions.
/// 5. logging - records the (possibly normalised) outcome last.
List<Interceptor> buildInterceptors({
  required Dio dio,
  required SessionManager sessionManager,
  required SessionRefreshBridge bridge,
  required AppLogger logger,
  required bool enableLogging,
  Future<bool> Function()? isOnline,
  ReachabilityReporter? reachability,
}) => [
  if (reachability != null) ReachabilityInterceptor(reachability),
  AuthInterceptor(sessionManager: sessionManager),
  SessionRefreshInterceptor(
    dio: dio,
    sessionManager: sessionManager,
    bridge: bridge,
    logger: logger,
  ),
  RetryInterceptor(dio: dio, isOnline: isOnline),
  ErrorInterceptor(),
  buildLoggingInterceptor(talker: logger.talker, enabled: enableLogging),
];

/// Builds the app's configured [Dio] instance (see [buildInterceptors]).
Dio buildDio({
  required Env env,
  required SessionManager sessionManager,
  required SessionRefreshBridge bridge,
  required AppLogger logger,
  HttpClientAdapter? adapter,
  Future<bool> Function()? isOnline,
  ReachabilityReporter? reachability,
}) {
  final baseOptions = BaseOptions(
    baseUrl: env.apiBaseUrl,
    connectTimeout: env.connectTimeout,
    receiveTimeout: env.receiveTimeout,
    contentType: 'application/json',
  );

  final dio = Dio(baseOptions);
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll(
    buildInterceptors(
      dio: dio,
      sessionManager: sessionManager,
      bridge: bridge,
      logger: logger,
      enableLogging: env.enableLogging,
      isOnline: isOnline,
      reachability: reachability,
    ),
  );
  return dio;
}
