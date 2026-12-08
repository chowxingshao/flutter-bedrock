import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/http_reachability_probe.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final Future<ResponseBody> Function(RequestOptions options) reply;
  RequestOptions? last;
  int closes = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    last = options;
    return reply(options);
  }

  @override
  void close({bool force = false}) => closes++;
}

void main() {
  test('any HTTP reply is reachable, 404 and 500 included', () async {
    for (final status in [200, 404, 500, 503]) {
      final adapter = _Adapter(
        (_) async => ResponseBody.fromString('<html>', status),
      );
      final probe = HttpReachabilityProbe(
        baseUrl: 'https://api.example.test',
        path: '/health',
        adapter: adapter,
      );
      expect(await probe.call(), isTrue, reason: '$status');
      expect(adapter.last!.uri.toString(), 'https://api.example.test/health');
    }
  });

  test('a connection error or timeout is unreachable', () async {
    for (final error in [
      (RequestOptions o) =>
          DioException.connectionError(requestOptions: o, reason: 'down'),
      (RequestOptions o) => DioException.connectionTimeout(
        requestOptions: o,
        timeout: const Duration(seconds: 5),
      ),
    ]) {
      final probe = HttpReachabilityProbe(
        baseUrl: 'https://api.example.test',
        path: '/',
        adapter: _Adapter((o) async => throw error(o)),
      );
      expect(await probe.call(), isFalse);
    }
  });

  test('closing a probe leaves an injected adapter open', () async {
    final adapter = _Adapter((_) async => ResponseBody.fromString('', 200));
    final probe = HttpReachabilityProbe(
      baseUrl: 'https://api.example.test',
      path: '/',
      adapter: adapter,
    );
    expect(await probe.call(), isTrue);
    probe.close();
    expect(adapter.closes, 0);
  });
}
