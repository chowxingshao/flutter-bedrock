import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/composition/auth_composition.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyStorage extends SecureStorage {
  @override
  Future<String?> read(String key) async => null;
}

class _SeededStorage extends SecureStorage {
  final values = <String, String>{
    SecureStorageKeys.sessionToken: 'access',
    SecureStorageKeys.refreshToken: 'refresh',
  };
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

/// Answers every request with a valid `/auth/me` user and records, per
/// request, whether the refresher was registered at that moment.
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.bridge);
  final SessionRefreshBridge bridge;
  final registeredAtRequest = <bool>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    registeredAtRequest.add(bridge.current != null);
    final body = jsonEncode({
      'id': 'u1',
      'displayName': 'User',
      'email': 'user@example.com',
      'roles': <String>[],
    });
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  BaseApi api() => BaseApi(Dio());

  test('auth disabled: nothing is built or registered', () async {
    final bridge = SessionRefreshBridge();
    final repo = await composeAuth(
      authEnabled: false,
      restoreSession: true,
      api: api(),
      session: SessionManager(_EmptyStorage()),
      bridge: bridge,
    );
    expect(repo, isNull);
    expect(bridge.current, isNull);
  });

  test('auth enabled: the repository is the registered refresher', () async {
    final bridge = SessionRefreshBridge();
    final session = SessionManager(_EmptyStorage());
    final repo = await composeAuth(
      authEnabled: true,
      restoreSession: true,
      api: api(),
      session: session,
      bridge: bridge,
    );
    expect(bridge.current, same(repo));
    expect(session.status, AuthStatus.unauthenticated);
  });

  test(
    'the refresher is registered before restore makes its request',
    () async {
      final bridge = SessionRefreshBridge();
      final adapter = _RecordingAdapter(bridge);
      final repo = await composeAuth(
        authEnabled: true,
        restoreSession: true,
        api: BaseApi(Dio()..httpClientAdapter = adapter),
        session: SessionManager(_SeededStorage()),
        bridge: bridge,
      );
      expect(adapter.registeredAtRequest, isNotEmpty);
      expect(adapter.registeredAtRequest.first, isTrue);
      expect(bridge.current, same(repo));
    },
  );

  test(
    'restoreSession false registers the refresher and sends no request',
    () async {
      final bridge = SessionRefreshBridge();
      final adapter = _RecordingAdapter(bridge);
      final session = SessionManager(_SeededStorage());
      final repo = await composeAuth(
        authEnabled: true,
        restoreSession: false,
        api: BaseApi(Dio()..httpClientAdapter = adapter),
        session: session,
        bridge: bridge,
      );
      expect(repo, isNotNull);
      expect(bridge.current, same(repo));
      expect(adapter.registeredAtRequest, isEmpty);
      expect(session.status, AuthStatus.unknown);
    },
  );
}
