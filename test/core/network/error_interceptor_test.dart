import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

class _Handler extends ErrorInterceptorHandler {
  DioException? passed;
  @override
  void next(DioException err) => passed = err;
}

void main() {
  test('maps a raw DioException to an AppException', () {
    final handler = _Handler();
    ErrorInterceptor().onError(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      ),
      handler,
    );
    expect(handler.passed!.error, isA<NetworkException>());
  });

  test('keeps an AppException that is already attached', () {
    final handler = _Handler();
    const typed = NetworkException('offline during refresh');
    ErrorInterceptor().onError(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 401,
        ),
        type: DioExceptionType.badResponse,
        error: typed,
      ),
      handler,
    );
    expect(handler.passed!.error, same(typed));
  });
}
