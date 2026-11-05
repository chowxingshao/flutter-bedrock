import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  test(
    'demo identity restores permissions and logout clears credentials',
    () async {
      final storage = MemoryStorage();
      final session = SessionManager(storage);
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
        ..httpClientAdapter = MockDioAdapter(MockBackend());
      dio.interceptors.add(AuthInterceptor(sessionManager: session));
      final repo = DemoAuthRepository(BaseApi(dio), session);
      expect((await repo.signIn('bad@example.com', 'bad')).isFailure, isTrue);
      final result = await repo.signIn('viewer@example.com', 'demo1234');
      expect(result.valueOrNull!.roles, contains('items.read'));
      expect(result.valueOrNull!.roles, isNot(contains('items.write')));
      final restored = await repo.restore();
      expect(restored.valueOrNull!.email, 'viewer@example.com');
      await repo.signOut();
      expect(session.isAuthenticated, isFalse);
      expect(storage.values[SecureStorageKeys.sessionToken], isNull);
      expect(storage.values[SecureStorageKeys.savedPassword], isNull);
    },
  );
}
