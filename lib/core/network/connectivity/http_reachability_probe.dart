import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';

/// Asks the backend for [path] and reports whether **any** HTTP reply came
/// back. A 404 or a 500 still proves the backend is reachable; only a
/// connection error, a timeout or a TLS failure does not. A certificate pin
/// mismatch counts as reachable.
///
/// Uses its own [Dio] with no interceptors (no auth, retry or logging) and a
/// short timeout. Pass the main Dio's adapter so mock mode probes the mock.
class HttpReachabilityProbe {
  HttpReachabilityProbe({
    required String baseUrl,
    required String path,
    HttpClientAdapter? adapter,
    Duration timeout = const Duration(seconds: 5),
  }) : _path = path,
       _ownsAdapter = adapter == null,
       _dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: timeout,
           receiveTimeout: timeout,
           responseType: ResponseType.plain,
           validateStatus: (_) => true,
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  final Dio _dio;
  final String _path;
  // An injected adapter belongs to the main Dio; closing it here would close
  // the main client's adapter too.
  final bool _ownsAdapter;

  Future<bool> call() async {
    try {
      await _dio.get<String>(_path);
      return true;
    } on DioException catch (e) {
      // A pin mismatch means something answered on that host; reporting
      // "offline" would hide the security error the screens show.
      return e.error is CertificatePinMismatch;
    } on Object {
      return false;
    }
  }

  /// Closes the probe's own Dio. With an injected adapter the Dio holds no
  /// resources of its own, so nothing is closed.
  void close() {
    if (_ownsAdapter) _dio.close();
  }
}
