import 'package:dio/dio.dart';

/// Asks the backend for [path] and reports whether **any** HTTP reply came
/// back. A 404 or a 500 still proves the backend is reachable; only a
/// connection error, a timeout or a TLS failure does not.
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

  Future<bool> call() async {
    try {
      await _dio.get<String>(_path);
      return true;
    } on Object {
      return false;
    }
  }

  void close() => _dio.close();
}
