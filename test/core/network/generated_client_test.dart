import 'package:bedrock_api/bedrock_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  test(
    'generated client reuses shared transport without duplicate interceptors',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
        ..httpClientAdapter = MockDioAdapter(MockBackend());
      final before = dio.interceptors.length;
      final client = BedrockApi(dio: dio, interceptors: []).getItemsApi();
      expect(dio.interceptors.length, before);
      final list = await client.listItems();
      expect(list.data!.total, 3);
      final created = await client.createItem(
        itemDraft: ItemDraft(name: 'Generated item'),
      );
      expect(created.data!.name, 'Generated item');
      final deleted = await client.deleteItem(id: created.data!.id);
      expect(deleted.statusCode, 204);
    },
  );

  test(
    'a generated-client 401 is refreshed and replayed on the shared Dio',
    () async {
      var now = DateTime.utc(2026, 12, 4, 9);
      final storage = _MemoryStorage();
      final session = SessionManager(storage);
      final bridge = SessionRefreshBridge();
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
        ..httpClientAdapter = MockDioAdapter(
          MockBackend(clock: () => now, requireAuth: true),
        );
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
      final repo = DemoAuthRepository(BaseApi(dio), session);
      bridge.register(repo);
      await repo.signIn('admin@example.com', 'demo1234');
      now = now.add(const Duration(minutes: 5));

      final me = await BedrockApi(
        dio: dio,
        interceptors: [],
      ).getAuthApi().currentUser();

      expect(me.data!.email, 'admin@example.com');
    },
  );
}
