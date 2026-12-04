import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/error/error_mapper.dart';

/// Converts transport-level [DioException]s into the app's typed
/// `AppException` and stashes it on [DioException.error].
///
/// `BaseApi` reads this back so callers always receive a typed failure. Having
/// it as an interceptor (rather than only inside BaseApi) means any direct Dio
/// usage benefits from the same normalised errors. An AppException already
/// attached to the error is kept.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // An earlier interceptor (the session refresh) may already have attached
    // the precise failure, e.g. "offline" for a 401 whose refresh could not
    // reach the server. Keep it rather than re-deriving one from the status.
    if (err.error is AppException) {
      handler.next(err);
      return;
    }
    handler.next(err.copyWith(error: mapDioException(err)));
  }
}
