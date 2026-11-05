import 'package:flutter_bedrock/core/error/error_mapper.dart';
import 'package:dio/dio.dart';

/// Converts transport-level [DioException]s into the app's typed
/// `AppException` and stashes it on [DioException.error].
///
/// `BaseApi` reads this back so callers always receive a typed failure. Having
/// it as an interceptor (rather than only inside BaseApi) means any direct Dio
/// usage benefits from the same normalised errors.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final mapped = err.copyWith(error: mapDioException(err));
    handler.next(mapped);
  }
}
