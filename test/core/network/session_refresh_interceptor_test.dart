// Only Completer: dart:async's TimeoutException would clash with the app's.
import 'dart:async' show Completer;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

class _ThrowingDeleteStorage extends _MemoryStorage {
  @override
  Future<void> delete(String key) async => throw StateError('disk full');
}

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Replies with [respond]'s status. A path in [holds] waits for its
/// completer before replying, so a test can make a 401 arrive late.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final int Function(RequestOptions options) respond;
  final holds = <String, Completer<void>>{};

  /// The Authorization header as sent on each attempt, recorded by value.
  final authHeaders = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    authHeaders.add(options.headers['Authorization']);
    await holds.remove(options.path)?.future;
    return ResponseBody.fromString(
      '{"ok":true}',
      respond(options),
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Refresher implements SessionRefresher {
  _Refresher(this.session);
  final SessionManager session;
  int calls = 0;
  Completer<void>? gate;
  Object? error;
  String token = 'new';

  @override
  Future<void> refresh() async {
    calls++;
    final generation = session.generation;
    final issued = token;
    if (gate != null) await gate!.future;
    // The test deliberately throws non-Exception objects too.
    // ignore: only_throw_errors
    if (error != null) throw error!;
    await session.updateTokens(
      generation: generation,
      sessionToken: issued,
      refreshToken: 'r-$issued',
    );
  }
}

class _Recording implements LogTransport {
  final entries = <LogEntry>[];
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => entries.add(entry);
}

int _newTokenOk(RequestOptions o) =>
    o.headers['Authorization'] == 'Bearer new' ? 200 : 401;

class _Harness {
  _Harness._(
    this.dio,
    this.api,
    this.adapter,
    this.session,
    this.refresher,
    this.bridge,
    this.logs,
  );

  final Dio dio;
  final BaseApi api;
  final _Adapter adapter;
  final SessionManager session;
  final _Refresher refresher;
  final SessionRefreshBridge bridge;
  final _Recording logs;

  static Future<_Harness> create({
    int Function(RequestOptions) respond = _newTokenOk,
    bool registerRefresher = true,
    SecureStorage? storage,
  }) async {
    final session = SessionManager(storage ?? _MemoryStorage());
    await session.markAuthenticated(sessionToken: 'old', refreshToken: 'r-old');
    final bridge = SessionRefreshBridge();
    final refresher = _Refresher(session);
    if (registerRefresher) bridge.register(refresher);
    final logs = _Recording();
    final logger = AppLogger(
      talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
    )..addTransport(logs);
    final adapter = _Adapter(respond);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: session,
        bridge: bridge,
        logger: logger,
        enableLogging: true,
      ),
    );
    return _Harness._(
      dio,
      BaseApi(dio),
      adapter,
      session,
      refresher,
      bridge,
      logs,
    );
  }

  Future<Result<Object?>> get(String path, {Map<String, dynamic>? headers}) =>
      api.get<Object?>(path, parser: (json) => json, headers: headers);
}

void main() {
  test('concurrent 401s share one refresh and all succeed', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();

    final results = [h.get('/a'), h.get('/b'), h.get('/c')];
    await pumpEventQueue();
    h.refresher.gate!.complete();

    for (final result in await Future.wait(results)) {
      expect(result.isSuccess, isTrue);
    }
    expect(h.refresher.calls, 1);
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer new'), hasLength(3));
  });

  test(
    'a request sent before a finished refresh is replayed without refreshing again',
    () async {
      final h = await _Harness.create();
      final late401 = Completer<void>();
      h.adapter.holds['/b'] = late401;
      // /b is sent with the old token, and its reply is held back ...
      final b = h.get('/b');
      await pumpEventQueue();
      // ... while /a's 401 triggers a refresh that completes.
      expect((await h.get('/a')).isSuccess, isTrue);
      // /b's 401 now arrives: it was sent before that refresh, so it is only
      // replayed.
      late401.complete();
      expect((await b).isSuccess, isTrue);
      expect(h.refresher.calls, 1);
    },
  );

  test('still 401 after a refresh expires the session once', () async {
    final h = await _Harness.create(respond: (_) => 401);

    final result = await h.get('/a');

    expect(result.errorOrNull, isA<UnauthorizedException>());
    expect(h.refresher.calls, 1);
    expect(h.session.lastSignOutReason, SignOutReason.expired);
  });

  test('skipRefresh, skipAuth and no refresher pass the 401 through', () async {
    final h = await _Harness.create(respond: (_) => 401);
    await h.get('/a', headers: BaseApi.skipRefresh);
    await h.get('/b', headers: BaseApi.skipAuth);
    expect(h.refresher.calls, 0);
    expect(h.session.isAuthenticated, isTrue);

    final noRefresher = await _Harness.create(
      respond: (_) => 401,
      registerRefresher: false,
    );
    final result = await noRefresher.get('/a');
    expect(result.errorOrNull, isA<UnauthorizedException>());
    expect(noRefresher.session.isAuthenticated, isTrue);
  });

  for (final transient in <AppException>[
    const NetworkException('offline'),
    const TimeoutException('slow'),
    const ServerException('boom'),
    const MaintenanceException('down'),
    // The connection dropped after connecting: no response, so no answer.
    UnknownException(
      'connection reset',
      cause: DioException(requestOptions: RequestOptions(path: '/refresh')),
    ),
  ]) {
    test('a ${transient.runtimeType} refresh keeps the session', () async {
      final h = await _Harness.create();
      h.refresher.error = transient;

      final result = await h.get('/a');

      expect(result.errorOrNull, same(transient));
      expect(h.session.isAuthenticated, isTrue);
      h.refresher.error = null;
      expect((await h.get('/b')).isSuccess, isTrue);
      expect(h.refresher.calls, 2);
    });
  }

  for (final refused in <Object>[
    const UnauthorizedException('refresh token revoked'),
    const ForbiddenException('refresh not allowed'),
    StateError('refresher bug'),
  ]) {
    test(
      'a refused refresh (${refused.runtimeType}) expires the session',
      () async {
        final h = await _Harness.create();
        h.refresher.gate = Completer<void>();
        h.refresher.error = refused;

        final results = [h.get('/a'), h.get('/b')];
        await pumpEventQueue();
        h.refresher.gate!.complete();

        for (final result in await Future.wait(results)) {
          expect(result.errorOrNull, isA<UnauthorizedException>());
        }
        expect(h.session.lastSignOutReason, SignOutReason.expired);
        expect(h.refresher.calls, 1);
      },
    );
  }

  test('a sign-out during the refresh stops the replay', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();
    final pending = h.get('/a');
    await pumpEventQueue();

    await h.session.signOut();
    h.refresher.gate!.complete();

    expect((await pending).errorOrNull, isA<UnauthorizedException>());
    expect(h.session.sessionToken, isNull);
    expect(h.adapter.authHeaders, hasLength(1));
  });

  test(
    'a refresh that resolves after another sign-in changes nothing',
    () async {
      final h = await _Harness.create();
      h.refresher.gate = Completer<void>();
      final pending = h.get('/a');
      await pumpEventQueue();

      await h.session.signOut();
      await h.session.markAuthenticated(sessionToken: 'b', refreshToken: 'r-b');
      h.refresher.gate!.complete();

      expect((await pending).errorOrNull, isA<UnauthorizedException>());
      expect(h.session.sessionToken, 'b');
      expect(h.session.refreshToken, 'r-b');
      expect(h.session.isAuthenticated, isTrue);
      // /a was sent once with the old token and never replayed as 'b'.
      expect(h.adapter.authHeaders, ['Bearer old']);
    },
  );

  test(
    'a 401 from an earlier session neither refreshes nor replays',
    () async {
      final h = await _Harness.create();
      final late401 = Completer<void>();
      h.adapter.holds['/a'] = late401;
      final pending = h.get('/a');
      await pumpEventQueue();

      await h.session.signOut();
      await h.session.markAuthenticated(sessionToken: 'b', refreshToken: 'r-b');
      late401.complete();

      expect((await pending).errorOrNull, isA<UnauthorizedException>());
      expect(h.refresher.calls, 0);
      expect(h.session.sessionToken, 'b');
      expect(h.adapter.authHeaders, ['Bearer old']);
    },
  );

  test(
    'a refused refresh from an earlier session does not expire the new one',
    () async {
      final h = await _Harness.create();
      h.refresher.gate = Completer<void>();
      h.refresher.error = const UnauthorizedException('revoked at logout');
      final pending = h.get('/a');
      await pumpEventQueue();

      await h.session.signOut();
      await h.session.markAuthenticated(sessionToken: 'b', refreshToken: 'r-b');
      h.refresher.gate!.complete();

      expect((await pending).errorOrNull, isA<UnauthorizedException>());
      expect(h.session.isAuthenticated, isTrue);
      expect(h.session.sessionToken, 'b');
    },
  );

  test(
    "a new session's 401 does not wait for the previous session's refresh",
    () async {
      final h = await _Harness.create();
      final oldGate = h.refresher.gate = Completer<void>();
      final a = h.get('/a');
      await pumpEventQueue();

      await h.session.signOut();
      await h.session.markAuthenticated(sessionToken: 'b', refreshToken: 'r-b');
      h.refresher.gate = null;
      // 'b' is refused, so /b needs its own refresh.
      final b = await h.get('/b');
      oldGate.complete();

      expect(b.isSuccess, isTrue);
      expect((await a).errorOrNull, isA<UnauthorizedException>());
      expect(h.refresher.calls, 2);
      expect(h.session.sessionToken, 'new');
      expect(h.session.isAuthenticated, isTrue);
    },
  );

  test('a caller that cancels while waiting is not replayed', () async {
    final h = await _Harness.create();
    h.refresher.gate = Completer<void>();
    final cancel = CancelToken();
    final cancelled = h.dio.get<dynamic>('/a', cancelToken: cancel);
    final other = h.get('/b');
    await pumpEventQueue();

    cancel.cancel();
    h.refresher.gate!.complete();

    await expectLater(
      cancelled,
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.cancel,
        ),
      ),
    );
    expect((await other).isSuccess, isTrue);
    // The cancelled request was sent once and never replayed.
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer old'), hasLength(2));
    expect(h.adapter.authHeaders.where((a) => a == 'Bearer new'), hasLength(1));
  });

  test('a FormData upload is replayed with its parts', () async {
    final h = await _Harness.create();
    final form = FormData.fromMap({'name': 'lamp'});

    final response = await h.dio.post<dynamic>('/upload', data: form);

    expect(response.statusCode, 200);
    expect(h.refresher.calls, 1);
  });

  test('a Stream body is not replayed; the session is kept', () async {
    final h = await _Harness.create();

    final call = h.dio.post<dynamic>(
      '/stream',
      data: Stream<List<int>>.value([1, 2, 3]),
      options: Options(headers: {Headers.contentLengthHeader: 3}),
    );

    await expectLater(call, throwsA(isA<DioException>()));
    expect(h.refresher.calls, 1);
    expect(h.session.isAuthenticated, isTrue);
    expect(h.adapter.authHeaders, hasLength(1));
  });

  test(
    'the replay is logged once and tokens never reach a transport',
    () async {
      final h = await _Harness.create();
      h.refresher.error = const NetworkException(
        'refresh failed for token r-old',
      );

      await h.get('/a?secret=1');

      final text = h.logs.entries
          .map((e) => '${e.message} ${e.context} ${e.errorMessage}')
          .join('\n');
      expect(text, isNot(contains('r-old')));
      expect(text, isNot(contains('Bearer old')));
      expect(text, isNot(contains('secret=1')));
      expect(
        h.logs.entries.where((e) => e.message == 'HTTP session refresh failed'),
        hasLength(1),
      );
    },
  );

  test(
    'a stale request waits for a refresh in flight instead of replaying',
    () async {
      var accepted = 'Bearer new';
      final h = await _Harness.create(
        respond: (o) => o.headers['Authorization'] == accepted ? 200 : 401,
      );
      // X is sent at epoch 0 and its 401 is held back.
      final xHold = Completer<void>();
      h.adapter.holds['/x'] = xHold;
      final x = h.get('/x');
      await pumpEventQueue();
      // Refresh 1 completes through /a.
      expect((await h.get('/a')).isSuccess, isTrue);
      // Tokens rotate: only 'newer' is accepted from now on.
      accepted = 'Bearer newer';
      h.refresher.token = 'newer';
      // Y starts refresh 2 and holds it open.
      h.refresher.gate = Completer<void>();
      final y = h.get('/y');
      await pumpEventQueue();
      // X's stale 401 arrives while refresh 2 is running.
      xHold.complete();
      await pumpEventQueue();
      h.refresher.gate!.complete();

      expect((await y).isSuccess, isTrue);
      expect((await x).isSuccess, isTrue);
      expect(h.session.isAuthenticated, isTrue);
      expect(h.refresher.calls, 2);
    },
  );

  test(
    'a storage failure while expiring still completes the request',
    () async {
      final h = await _Harness.create(storage: _ThrowingDeleteStorage());
      h.refresher.error = const UnauthorizedException('revoked');

      final result = await h.get('/a').timeout(const Duration(seconds: 5));

      expect(result.errorOrNull, isA<UnauthorizedException>());
    },
  );

  test('a non-AppException refresher error is never logged verbatim', () async {
    final h = await _Harness.create();
    h.refresher.error = const FormatException('unexpected body: secret-new');

    await h.get('/a');

    final text = h.logs.entries
        .map((e) => '${e.message} ${e.context} ${e.errorMessage}')
        .join(' | ');
    expect(text, isNot(contains('secret-new')));
    expect(h.session.lastSignOutReason, SignOutReason.expired);
  });
}
