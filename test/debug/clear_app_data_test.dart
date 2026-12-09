import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/debug/clear_app_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

void main() {
  late _MockSecureStorage secure;
  late SessionManager session;
  late KeyValueStore store;

  setUp(() async {
    secure = _MockSecureStorage();
    when(() => secure.write(any(), any())).thenAnswer((_) async {});
    when(() => secure.delete(any())).thenAnswer((_) async {});
    when(() => secure.clear()).thenAnswer((_) async {});
    SharedPreferences.setMockInitialValues({'seeded': 'yes'});
    store = await KeyValueStore.create();
    session = SessionManager(secure);
    await session.markAuthenticated(
      sessionToken: 'access',
      refreshToken: 'refresh',
    );
  });

  test('signs out and wipes secure storage and preferences', () async {
    await clearAppData(session: session, store: store, secureStorage: secure);
    expect(session.status, AuthStatus.unauthenticated);
    expect(store.getString('seeded'), isNull);
    verify(() => secure.clear()).called(1);
  });

  test('also empties the database when one is given', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database.putCache('k', 'v');
    await clearAppData(
      session: session,
      store: store,
      secureStorage: secure,
      database: database,
    );
    expect(await database.readCache('k'), isNull);
    expect(session.status, AuthStatus.unauthenticated);
  });

  test('works while signed out', () async {
    await session.signOut();
    await clearAppData(session: session, store: store, secureStorage: secure);
    expect(store.getString('seeded'), isNull);
    verify(() => secure.clear()).called(1);
  });
}
