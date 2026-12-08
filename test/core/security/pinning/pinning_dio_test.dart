import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/connectivity/http_reachability_probe.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/tls_fixtures.dart';

class _Reporter implements ReachabilityReporter {
  int checks = 0;
  int successes = 0;
  @override
  Future<void> checkNow() async => checks++;
  @override
  void reportSuccess() => successes++;
}

void main() {
  late TlsTestServer server;
  setUp(() async => server = await TlsTestServer.start());
  tearDown(() => server.close());

  Future<T> pinned<T>(Set<String> pins, Future<T> Function() body) =>
      HttpOverrides.runWithHttpOverrides(
        body,
        PinningHttpOverrides(
          PinSet({'localhost': pins}),
          context: clientContextTrusting('rsa'),
        ),
      );

  test('through Dio: one attempt, typed failure, not offline', () async {
    final reporter = _Reporter();
    final failure = await pinned({otherPin, ecPin}, () async {
      final dio = Dio(BaseOptions(baseUrl: server.uri('localhost').toString()));
      dio.interceptors.addAll([
        ReachabilityInterceptor(reporter),
        RetryInterceptor(dio: dio, delay: (_) async {}),
        ErrorInterceptor(),
      ]);
      try {
        await dio.get<String>(
          '/items',
          options: Options(headers: {'Authorization': 'Bearer secret'}),
        );
        return null;
      } on DioException catch (e) {
        return e.error;
      } finally {
        dio.close(force: true);
      }
    });
    expect(failure, isA<CertificatePinningException>());
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
    expect(reporter.checks, 0);
    expect(reporter.successes, 0);
  });

  test('through Dio: a matching pin succeeds', () async {
    final body = await pinned({otherPin, rsaPin}, () async {
      final dio = Dio();
      try {
        return (await dio.get<String>(server.uri('localhost').toString())).data;
      } finally {
        dio.close(force: true);
      }
    });
    expect(body, 'ok');
  });

  test('the reachability probe is pinned and reports reachable', () async {
    final reachable = await pinned({otherPin, ecPin}, () async {
      final probe = HttpReachabilityProbe(
        baseUrl: server.uri('localhost').toString(),
        path: '/health',
      );
      try {
        return await probe.call();
      } finally {
        probe.close();
      }
    });
    expect(reachable, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
  });

  test("a stalled TLS handshake still hits Dio's connect timeout", () async {
    // Accepts TCP but never answers the TLS handshake.
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add);
    addTearDown(() async {
      for (final socket in held) {
        socket.destroy();
      }
      await silent.close();
    });
    final type = await pinned({otherPin, rsaPin}, () async {
      final dio = Dio(
        BaseOptions(connectTimeout: const Duration(milliseconds: 500)),
      );
      try {
        await dio.get<String>('https://localhost:${silent.port}/');
        return null;
      } on DioException catch (e) {
        return e.type;
      } finally {
        dio.close(force: true);
      }
    });
    expect(type, DioExceptionType.connectionTimeout);
  });
}
