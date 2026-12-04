import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/composition/database_composition.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

void main() {
  late KeyValueStore store;
  late SessionManager session;
  late Directory temp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    final secure = _MockSecureStorage();
    when(() => secure.delete(any())).thenAnswer((_) async {});
    session = SessionManager(secure);
    temp = Directory.systemTemp.createTempSync('bedrock_db_');
  });

  tearDown(() async {
    await getIt.reset();
    temp.deleteSync(recursive: true);
  });

  Future<AppDatabase?> compose({
    bool enabled = true,
    bool authEnabled = true,
    NativeDatabase? executor,
  }) => composeDatabase(
    enabled: enabled,
    authEnabled: authEnabled,
    session: session,
    store: store,
    logger: AppLogger(),
    executor: executor ?? NativeDatabase.memory(),
  );

  File file() => File('${temp.path}/app.sqlite');

  test('disabled: nothing is constructed or registered', () async {
    expect(await compose(enabled: false), isNull);
    expect(getIt.isRegistered<AppDatabase>(), isFalse);
  });

  test('a session end wipes the database and clears the flag', () async {
    final database = (await compose())!;
    expect(getIt<AppDatabase>(), same(database));
    await database.putCache('k', 'v');

    await session.signOut();

    expect(await database.readCache('k'), isNull);
    expect(store.getBool(PrefKeys.databaseWipePending), isNull);
  });

  test('with auth off a session end wipes nothing', () async {
    final database = (await compose(authEnabled: false))!;
    await database.putCache('k', 'v');
    await session.signOut();
    expect(await database.readCache('k'), isNotNull);
  });

  test('a leftover wipe runs before the database is returned', () async {
    final first = AppDatabase(NativeDatabase(file()));
    await first.putCache('k', 'v');
    await first.close();
    await store.setBool(PrefKeys.databaseWipePending, value: true);

    final database = (await compose(executor: NativeDatabase(file())))!;

    expect(await database.readCache('k'), isNull);
    expect(store.getBool(PrefKeys.databaseWipePending), isNull);
  });

  test(
    'a failing leftover wipe runs this launch without the database',
    () async {
      final first = AppDatabase(NativeDatabase(file()));
      await first.putCache('k', 'v');
      await first.customStatement(
        'CREATE TRIGGER keep_cache BEFORE DELETE ON cache_entries '
        "BEGIN SELECT RAISE(ABORT, 'wipe blocked'); END",
      );
      await first.close();
      await store.setBool(PrefKeys.databaseWipePending, value: true);

      expect(await compose(executor: NativeDatabase(file())), isNull);
      expect(getIt.isRegistered<AppDatabase>(), isFalse);
      expect(store.getBool(PrefKeys.databaseWipePending), isTrue);
    },
  );

  test('resetting GetIt (disposeDependencies) closes the database', () async {
    final database = (await compose())!;
    // Drift opens lazily; a never-used database has nothing to close.
    await database.putCache('k', 'v');

    await getIt.reset();

    await expectLater(database.readCache('k'), throwsA(isA<StateError>()));
  });
}
