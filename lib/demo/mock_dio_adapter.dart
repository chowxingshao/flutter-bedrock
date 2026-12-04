import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';

enum MockScenario { normal, unauthorized, forbidden, serverError, offline }

/// In-process transport; no socket, emulator host mapping, or mock server.
class MockDioAdapter implements HttpClientAdapter {
  MockDioAdapter(
    this.backend, {
    this.latency = Duration.zero,
    this.scenario = MockScenario.normal,
  });
  Duration latency;
  MockScenario scenario;
  final MockBackend backend;
  bool _closed = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (_closed) throw StateError('Mock adapter is closed');
    if (options.cancelToken?.isCancelled ?? false) {
      throw options.cancelToken!.cancelError!;
    }
    var canceled = false;
    final cancellation = cancelFuture?.then((_) {
      canceled = true;
    });
    await Future.any<void>([
      Future<void>.delayed(latency),
      ?cancellation,
    ]);
    if (canceled || (options.cancelToken?.isCancelled ?? false)) {
      throw options.cancelToken?.cancelError ??
          DioException.requestCancelled(
            requestOptions: options,
            reason: 'Canceled',
          );
    }
    if (_closed) throw StateError('Mock adapter is closed');
    if (scenario == MockScenario.offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Mock backend is offline',
      );
    }
    final failure = switch (scenario) {
      MockScenario.normal => null,
      MockScenario.unauthorized => 401,
      MockScenario.forbidden => 403,
      MockScenario.serverError => 500,
      MockScenario.offline => null,
    };
    if (failure != null) {
      return ResponseBody.fromString(
        jsonEncode({'code': 'DEMO_FAILURE', 'message': 'DEMO_FAILURE'}),
        failure,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    Object? body = options.data;
    if (body is String) body = jsonDecode(body);
    final response = await backend.handle(
      method: options.method,
      path: options.path,
      query: options.queryParameters,
      body: body,
      headers: options.headers,
    );
    return ResponseBody.fromString(
      response.body == null ? '' : jsonEncode(response.body),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {
    _closed = true;
  }
}
