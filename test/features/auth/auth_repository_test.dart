import 'dart:async';
import 'dart:io' show HttpException;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

/// Drops the connection after connecting (no response) on [path].
class _DroppingAdapter implements HttpClientAdapter {
  _DroppingAdapter(this.inner, this.path);
  final HttpClientAdapter inner;
  final String path;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (options.path == path) {
      throw const HttpException(
        'Connection closed before full header was received',
      );
    }
    return inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
}

/// Delivers the reply for a path in [holds] only once its completer
/// completes (the backend has already handled the request).
class _HoldingAdapter implements HttpClientAdapter {
  _HoldingAdapter(this.inner);
  final HttpClientAdapter inner;
  final holds = <String, Completer<void>>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final reply = await inner.fetch(options, requestStream, cancelFuture);
    await holds.remove(options.path)?.future;
    return reply;
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
}

class _Fixture {
  _Fixture({DateTime? start}) : now = start ?? DateTime.utc(2026, 12, 4, 9) {
    backend = MockBackend(clock: () => now, requireAuth: true);
    adapter = MockDioAdapter(backend);
    transport = _HoldingAdapter(adapter);
    session = SessionManager(storage);
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = transport;
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: session,
        bridge: bridge,
        logger: AppLogger(
          talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        enableLogging: false,
      ),
    );
    api = BaseApi(dio);
    repo = DemoAuthRepository(api, session);
    bridge.register(repo);
  }

  DateTime now;
  final storage = MemoryStorage();
  final bridge = SessionRefreshBridge();
  late final MockBackend backend;
  late final MockDioAdapter adapter;
  late final _HoldingAdapter transport;
  late final SessionManager session;
  late final BaseApi api;
  late final DemoAuthRepository repo;

  /// The session of the last [relaunch].
  late SessionManager restartedSession;

  /// A fresh app run over the same device storage and backend. [transport]
  /// replaces the network the restarted app sees (the backend is unchanged).
  DemoAuthRepository relaunch({HttpClientAdapter? transport}) {
    final restartedSession = this.restartedSession = SessionManager(storage);
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = transport ?? adapter;
    final restartedBridge = SessionRefreshBridge();
    dio.interceptors.addAll(
      buildInterceptors(
        dio: dio,
        sessionManager: restartedSession,
        bridge: restartedBridge,
        logger: AppLogger(
          talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        enableLogging: false,
      ),
    );
    final restarted = DemoAuthRepository(BaseApi(dio), restartedSession);
    restartedBridge.register(restarted);
    return restarted;
  }
}

void main() {
  test('sign-in stores both tokens; sign-out clears them', () async {
    final f = _Fixture();
    expect((await f.repo.signIn('bad@example.com', 'bad')).isFailure, isTrue);
    final result = await f.repo.signIn('viewer@example.com', 'demo1234');
    expect(result.valueOrNull!.roles, contains('items.read'));
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNotNull);

    await f.repo.signOut();

    expect(f.session.isAuthenticated, isFalse);
    expect(f.storage.values[SecureStorageKeys.sessionToken], isNull);
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNull);
    expect(f.storage.values[SecureStorageKeys.savedPassword], isNull);
  });

  test(
    'refresh() rotates the tokens; the old refresh token is refused',
    () async {
      final f = _Fixture();
      await f.repo.signIn('admin@example.com', 'demo1234');
      final oldRefresh = f.session.refreshToken!;

      await f.repo.refresh();

      expect(f.session.refreshToken, isNot(oldRefresh));
      final reused = await f.api.post<Object?>(
        '/auth/refresh',
        headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
        data: {'refreshToken': oldRefresh},
        parser: (json) => json,
      );
      expect(reused.isFailure, isTrue);
    },
  );

  test('refresh() without a refresh token throws Unauthorized', () async {
    final f = _Fixture();
    await f.session.markAuthenticated(sessionToken: 'demo-admin.a.0.0');
    await expectLater(f.repo.refresh(), throwsA(isA<UnauthorizedException>()));
  });

  test(
    'an expired access token at restore is refreshed transparently',
    () async {
      final f = _Fixture();
      await f.repo.signIn('admin@example.com', 'demo1234');
      f.now = f.now.add(const Duration(hours: 1));

      final restored = await f.relaunch().restore();

      expect(restored.valueOrNull!.email, 'admin@example.com');
    },
  );

  test(
    'a transient failure at restore keeps the session without a user',
    () async {
      final f = _Fixture();
      await f.repo.signIn('admin@example.com', 'demo1234');
      f.adapter.scenario = MockScenario.serverError;
      final restarted = f.relaunch();

      final restored = await restarted.restore();

      expect(restored.isFailure, isTrue);
      expect(f.storage.values[SecureStorageKeys.sessionToken], isNotNull);
      expect(f.storage.values[SecureStorageKeys.refreshToken], isNotNull);
    },
  );

  test(
    'a connection dropped at restore keeps the session without a user',
    () async {
      final f = _Fixture();
      await f.repo.signIn('admin@example.com', 'demo1234');
      final restarted = f.relaunch(
        transport: _DroppingAdapter(f.adapter, '/auth/me'),
      );

      final restored = await restarted.restore();

      expect(restored.errorOrNull, isA<UnknownException>());
      expect(f.restartedSession.isAuthenticated, isTrue);
      expect(f.restartedSession.currentUser, isNull);
      expect(f.storage.values[SecureStorageKeys.sessionToken], isNotNull);
      expect(f.storage.values[SecureStorageKeys.refreshToken], isNotNull);
    },
  );

  test('a refused refresh at restore expires the session', () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    f.backend.expireAllSessions();

    final restored = await f.relaunch().restore();

    expect(restored.isFailure, isTrue);
    expect(f.storage.values[SecureStorageKeys.sessionToken], isNull);
    expect(f.storage.values[SecureStorageKeys.refreshToken], isNull);
  });

  test(
    "an admin refresh resolving after the viewer signs in keeps the viewer's tokens",
    () async {
      final f = _Fixture();
      await f.repo.signIn('admin@example.com', 'demo1234');
      final hold = Completer<void>();
      f.transport.holds['/auth/refresh'] = hold;
      final adminRefresh = f.repo.refresh();
      await pumpEventQueue();

      await f.repo.signOut();
      await f.repo.signIn('viewer@example.com', 'demo1234');
      final viewerAccess = f.session.sessionToken;
      final viewerRefresh = f.session.refreshToken;
      hold.complete();
      await adminRefresh;

      expect(f.session.sessionToken, viewerAccess);
      expect(f.session.refreshToken, viewerRefresh);
      expect(f.storage.values[SecureStorageKeys.sessionToken], viewerAccess);
      expect(f.storage.values[SecureStorageKeys.refreshToken], viewerRefresh);
      final me = await f.repo.loadCurrentUser();
      expect(me.valueOrNull!.email, 'viewer@example.com');
    },
  );

  test('logout with an expired access token does not refresh', () async {
    final f = _Fixture();
    await f.repo.signIn('admin@example.com', 'demo1234');
    final refreshBefore = f.session.refreshToken;
    f.backend.expireAccessTokens();

    await f.repo.signOut();

    expect(f.session.isAuthenticated, isFalse);
    // The old refresh token was never spent: a refresh would have used it.
    final stillValid = await f.api.post<Object?>(
      '/auth/refresh',
      headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
      data: {'refreshToken': refreshBefore},
      parser: (json) => json,
    );
    expect(stillValid.isSuccess, isTrue);
  });

  test(
    'loadCurrentUser fills the user of a session restored offline',
    () async {
      final f = _Fixture();
      await f.repo.signIn('viewer@example.com', 'demo1234');
      f.adapter.scenario = MockScenario.serverError;
      final restarted = f.relaunch();
      await restarted.restore();
      f.adapter.scenario = MockScenario.normal;

      final loaded = await restarted.loadCurrentUser();

      expect(loaded.valueOrNull!.email, 'viewer@example.com');
    },
  );
}
