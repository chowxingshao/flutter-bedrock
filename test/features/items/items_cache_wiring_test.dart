import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/app/database/database_providers.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/fakes.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

void main() {
  ProviderContainer container(
    AppDatabase? database, {
    SessionManager? session,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        baseApiProvider.overrideWithValue(BaseApi(dio)),
        loggerProvider.overrideWithValue(fakeLogger),
        onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
        if (session != null) ...[
          authEnabledProvider.overrideWithValue(true),
          sessionManagerProvider.overrideWithValue(session),
        ],
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('without a database Items uses the network repository', () {
    expect(
      container(null).read(itemsRepositoryProvider),
      isA<ItemRepositoryImpl>(),
    );
  });

  test(
    'with a database the list is cached and shown from the cache next time',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final first = container(database);
      expect(first.read(itemsRepositoryProvider), isA<CachedItemRepository>());
      first.listen(itemsListProvider(const ItemQuery()), (_, _) {});
      await first.read(itemsListProvider(const ItemQuery()).future);

      final second = container(database);
      second.listen(itemsListProvider(const ItemQuery()), (_, _) {});
      final list = await second.read(
        itemsListProvider(const ItemQuery()).future,
      );
      expect(list.cachedAt, isNotNull);
      expect(list.items.map((i) => i.name), contains('Desk lamp'));
    },
  );

  test('itemProvider emits the item through the database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final c = container(database);
    c.listen(itemProvider('1'), (_, _) {});
    final entry = await c.read(itemProvider('1').future);
    expect(entry.value.name, 'Desk lamp');
    expect(await database.itemsDao.readItem('1'), isNotNull);
  });

  test(
    'a sign-out during a request keeps its response out of the cache',
    () async {
      final storage = _MockSecureStorage();
      when(() => storage.write(any(), any())).thenAnswer((_) async {});
      when(() => storage.delete(any())).thenAnswer((_) async {});
      final session = SessionManager(storage);
      addTearDown(session.dispose);
      await session.markAuthenticated(sessionToken: 'a');
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final c = container(database, session: session);
      final repository = c.read(itemsRepositoryProvider);
      expect(repository, isA<CachedItemRepository>());

      final pending = repository.get('1');
      await session.signOut(); // the mock backend answers later
      expect((await pending).isSuccess, isTrue);

      expect(await database.itemsDao.readItem('1'), isNull);
    },
  );

  test('with the session unchanged the same request is cached', () async {
    final storage = _MockSecureStorage();
    when(() => storage.write(any(), any())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    final session = SessionManager(storage);
    addTearDown(session.dispose);
    await session.markAuthenticated(sessionToken: 'a');
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final c = container(database, session: session);

    await c.read(itemsRepositoryProvider).get('1');

    expect(await database.itemsDao.readItem('1'), isNotNull);
  });
}
