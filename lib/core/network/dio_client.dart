import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/logging_interceptor.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';

/// Builds the app's configured [Dio] instance.
///
/// Interceptor order matters:
/// 1. [AuthInterceptor] â€” injects the bearer token.
/// 2. [ErrorInterceptor] â€” normalises [DioException] into typed AppExceptions.
/// 3. logging â€” records the (possibly normalised) outcome last.
Dio buildDio({
  required Env env,
  required SessionManager sessionManager,
  required AppLogger logger,
  HttpClientAdapter? adapter,
}) {
  final baseOptions = BaseOptions(
    baseUrl: env.apiBaseUrl,
    connectTimeout: env.connectTimeout,
    receiveTimeout: env.receiveTimeout,
    contentType: 'application/json',
  );

  final dio = Dio(baseOptions);
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll([
    AuthInterceptor(sessionManager: sessionManager),
    ErrorInterceptor(),
    buildLoggingInterceptor(talker: logger.talker, enabled: env.enableLogging),
  ]);

  return dio;
}
