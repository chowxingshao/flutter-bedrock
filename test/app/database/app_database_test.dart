import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() => database = AppDatabase(NativeDatabase.memory()));
  tearDown(() => database.close());

  test('cache entries round-trip, update, and delete', () async {
    expect(await database.readCache('k'), isNull);
    await database.putCache('k', 'v1');
    await database.putCache('k', 'v2');
    expect((await database.readCache('k'))!.value, 'v2');
    await database.deleteCache('k');
    expect(await database.readCache('k'), isNull);
  });

  test('clearCache removes every entry', () async {
    await database.putCache('a', '1');
    await database.putCache('b', '2');
    await database.clearCache();
    expect(await database.readCache('a'), isNull);
    expect(await database.readCache('b'), isNull);
  });

  test('wipeUserData empties every table', () async {
    await database.putCache('a', '1');
    await database.wipeUserData();
    for (final table in database.allTables) {
      final rows = await database.select(table).get();
      expect(rows, isEmpty, reason: table.actualTableName);
    }
  });
}
