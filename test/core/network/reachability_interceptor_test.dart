import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_test/flutter_test.dart';

class _Reporter implements ReachabilityReporter {
  int checks = 0;
  int successes = 0;
  @override
  Future<void> checkNow() async => checks++;
  @override
  void reportSuccess() => successes++;
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final Future<ResponseBody> Function(RequestOptions options) reply;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => reply(options);
  @override
  void close({bool force = false}) {}
}

Dio _dio(_Reporter reporter, _Adapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ReachabilityInterceptor(reporter));

void main() {
  test('a reply reports success', () async {
    final reporter = _Reporter();
    await _dio(
      reporter,
      _Adapter((_) async => ResponseBody.fromString('{}', 200)),
    ).get<dynamic>('/items');
    expect(reporter.successes, 1);
    expect(reporter.checks, 0);
  });

  test('an error with a response is still a reply', () async {
    final reporter = _Reporter();
    await expectLater(
      _dio(
        reporter,
        _Adapter((_) async => ResponseBody.fromString('{}', 500)),
      ).get<dynamic>('/items'),
      throwsA(isA<DioException>()),
    );
    expect(reporter.successes, 1);
    expect(reporter.checks, 0);
  });

  test('a connection error or timeout asks for a check', () async {
    for (final make in [
      (RequestOptions o) =>
          DioException.connectionError(requestOptions: o, reason: 'down'),
      (RequestOptions o) => DioException.receiveTimeout(
        requestOptions: o,
        timeout: const Duration(seconds: 5),
      ),
    ]) {
      final reporter = _Reporter();
      await expectLater(
        _dio(reporter, _Adapter((o) async => throw make(o))).get<dynamic>('/'),
        throwsA(isA<DioException>()),
      );
      expect(reporter.checks, 1);
      expect(reporter.successes, 0);
    }
  });

  test('a cancelled request reports nothing', () async {
    final reporter = _Reporter();
    await expectLater(
      _dio(
        reporter,
        _Adapter(
          (o) async => throw DioException.requestCancelled(
            requestOptions: o,
            reason: 'x',
          ),
        ),
      ).get<dynamic>('/'),
      throwsA(isA<DioException>()),
    );
    expect(reporter.checks, 0);
    expect(reporter.successes, 0);
  });

  test('a pin mismatch is not a connection failure', () {
    for (final type in [
      DioExceptionType.unknown,
      DioExceptionType.connectionError,
    ]) {
      expect(
        isConnectionFailure(
          DioException(
            requestOptions: RequestOptions(path: '/'),
            type: type,
            error: const CertificatePinMismatch(host: 'h', receivedPin: null),
          ),
        ),
        isFalse,
        reason: '$type',
      );
    }
  });
}
