import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

/// Replies with the scripted outcomes in order: an `int` is a status code
/// (optionally with a Retry-After via [_WithRetryAfter]), a
/// [DioExceptionType] is thrown as a transport failure.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.script);
  final List<Object> script;
  final requests = <RequestOptions>[];

  /// The Authorization header as sent on each attempt. Recorded by value:
  /// a retry reuses the same RequestOptions object.
  final authHeaders = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    authHeaders.add(options.headers['Authorization']);
    final next = script.removeAt(0);
    if (next is DioExceptionType) {
      throw DioException(requestOptions: options, type: next);
    }
    if (next is _WithRetryAfter) {
      return ResponseBody.fromString(
        '{}',
        next.status,
        headers: {
          'retry-after': [next.value],
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      '{"ok":true}',
      next as int,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _WithRetryAfter {
  const _WithRetryAfter(this.status, this.value);
  final int status;
  final String value;
}

class _MockSession extends Mock implements SessionManager {}

class _TokenInterceptor extends Interceptor {
  _TokenInterceptor(this.token);
  final String Function() token;
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Authorization'] = 'Bearer ${token()}';
    handler.next(options);
  }
}

typedef _Harness = ({
  Dio dio,
  BaseApi api,
  _ScriptedAdapter adapter,
  List<Duration> delays,
});

_Harness _harness(
  List<Object> script, {
  bool online = true,
  Future<void> Function(Duration)? onDelay,
  String Function()? token,
  SessionManager? session,
}) {
  final delays = <Duration>[];
  final adapter = _ScriptedAdapter(script);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  dio.interceptors.addAll([
    if (token != null) _TokenInterceptor(token),
    if (session != null) AuthInterceptor(sessionManager: session),
    RetryInterceptor(
      dio: dio,
      isOnline: () async => online,
      random: Random(7),
      delay: (d) async {
        delays.add(d);
        await onDelay?.call(d);
      },
    ),
    ErrorInterceptor(),
  ]);
  return (dio: dio, api: BaseApi(dio), adapter: adapter, delays: delays);
}

Object? _ok(Map<String, dynamic> json) => json['ok'];

void main() {
  test('GET 503, 503, 200 succeeds after exactly two retries', () async {
    final h = _harness([503, 503, 200]);
    final result = await h.api.get('/items', parser: _ok);
    expect(result, isA<Success<Object?>>());
    expect(h.adapter.requests, hasLength(3));
    expect(h.delays, hasLength(2));
    // Jitter bounds: retry n waits between 50% and 100% of 400ms × 2ⁿ.
    expect(h.delays[0].inMilliseconds, inInclusiveRange(200, 400));
    expect(h.delays[1].inMilliseconds, inInclusiveRange(400, 800));
  });

  test('gives up after three attempts with a typed ServerException', () async {
    final h = _harness([503, 502, 504]);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(3));
    expect(result.errorOrNull, isA<ServerException>());
  });

  test('connection errors and timeouts are retried', () async {
    final h = _harness([
      DioExceptionType.connectionError,
      DioExceptionType.receiveTimeout,
      200,
    ]);
    final result = await h.api.get('/items', parser: _ok);
    expect(result, isA<Success<Object?>>());
    expect(h.adapter.requests, hasLength(3));
  });

  test('POST is not retried unless it opts in', () async {
    final h = _harness([503]);
    await h.api.post('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));

    final opted = _harness([503, 200]);
    final result = await opted.api.post('/items', parser: _ok, retry: true);
    expect(result, isA<Success<Object?>>());
    expect(opted.adapter.requests, hasLength(2));
  });

  test('GET can opt out', () async {
    final h = _harness([503]);
    await h.api.get('/items', parser: _ok, retry: false);
    expect(h.adapter.requests, hasLength(1));
  });

  for (final status in [400, 404, 500]) {
    test('$status is not retried', () async {
      final h = _harness([status]);
      await h.api.get('/items', parser: _ok);
      expect(h.adapter.requests, hasLength(1));
    });
  }

  test('Retry-After within the cap replaces the backoff', () async {
    final h = _harness([const _WithRetryAfter(503, '2'), 200]);
    await h.api.get('/items', parser: _ok);
    expect(h.delays, [const Duration(seconds: 2)]);
  });

  test('Retry-After beyond the cap stops retrying', () async {
    final h = _harness([const _WithRetryAfter(503, '30')]);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
    expect(result.errorOrNull, isA<MaintenanceException>());
  });

  test('offline fails fast without retrying', () async {
    final h = _harness([DioExceptionType.connectionError], online: false);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
    expect(result.errorOrNull, isA<NetworkException>());
  });

  test('a request cancelled during backoff stops there', () async {
    final token = CancelToken();
    final h = _harness([503, 200], onDelay: (_) async => token.cancel());
    await expectLater(
      h.dio.get<dynamic>('/items', cancelToken: token),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.cancel,
        ),
      ),
    );
    expect(h.adapter.requests, hasLength(1));
  });

  test('multipart and stream requests are never retried', () async {
    final multipart = _harness([503]);
    await expectLater(
      multipart.dio.post<dynamic>(
        '/upload',
        data: FormData.fromMap({'a': '1'}),
        options: Options(extra: RetryInterceptor.extraFor(true)),
      ),
      throwsA(isA<DioException>()),
    );
    expect(multipart.adapter.requests, hasLength(1));

    final stream = _harness([503]);
    await expectLater(
      stream.dio.get<dynamic>(
        '/events',
        options: Options(responseType: ResponseType.stream),
      ),
      throwsA(isA<DioException>()),
    );
    expect(stream.adapter.requests, hasLength(1));
  });

  test('a retry carries the current Authorization header', () async {
    var current = 'old';
    final h = _harness(
      [503, 200],
      token: () => current,
      onDelay: (_) async => current = 'new',
    );
    await h.api.get('/items', parser: _ok);
    expect(h.adapter.authHeaders, ['Bearer old', 'Bearer new']);
  });

  test('backoff is capped', () {
    const policy = RetryPolicy();
    expect(policy.backoff(10, 1), const Duration(seconds: 4));
    expect(policy.backoff(0, 0), const Duration(milliseconds: 200));
  });

  test('a retried skipAuth request never carries Authorization', () async {
    final session = _MockSession();
    when(() => session.sessionToken).thenReturn('secret');
    final h = _harness([503, 200], session: session);
    final result = await h.api.get(
      '/items',
      parser: _ok,
      headers: BaseApi.skipAuth,
    );
    expect(result, isA<Success<Object?>>());
    expect(h.adapter.authHeaders, [null, null]);
  });

  test('a session that ends during backoff is not replayed', () async {
    final session = _MockSession();
    when(() => session.sessionToken).thenReturn('secret');
    final h = _harness(
      [503, 200],
      session: session,
      onDelay: (_) async => when(() => session.sessionToken).thenReturn(null),
    );
    await h.api.get('/items', parser: _ok);
    expect(h.adapter.authHeaders, ['Bearer secret', null]);
  });

  test('an absurd Retry-After does not retry', () async {
    final h = _harness([const _WithRetryAfter(503, '99999999999999999')]);
    await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
  });

  test('a far-future HTTP-date Retry-After does not retry', () async {
    final h = _harness([
      const _WithRetryAfter(503, 'Fri, 31 Dec 2100 23:59:59 GMT'),
    ]);
    await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
  });
}
