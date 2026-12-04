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
}
