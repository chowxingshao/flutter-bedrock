import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

Item _item(String id, {String? name}) => Item(
  id: id,
  name: name ?? 'Item $id',
  description: '',
  status: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final now = DateTime(2026, 12, 4, 12);
  late AppDatabase database;
  late ItemsDao dao;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    dao = database.itemsDao;
  });
  tearDown(() => database.close());

  test('a saved first page reads back in order with its total', () async {
    await dao.saveFirstPage(
      'q=lamp',
      PageSlice(items: [_item('2'), _item('1')], total: 7),
      now,
    );

    final page = (await dao.readFirstPage('q=lamp'))!;
    expect(page.items.map((i) => i.id), ['2', '1']);
    expect(page.total, 7);
    expect(page.cachedAt, now);
    expect(await dao.readFirstPage('other'), isNull);
  });

  test('an empty first page is cached', () async {
    await dao.saveFirstPage(
      'q=none',
      const PageSlice(items: [], total: 0),
      now,
    );
    final page = (await dao.readFirstPage('q=none'))!;
    expect(page.items, isEmpty);
    expect(page.total, 0);
  });

  test('saving a query again replaces its order', () async {
    await dao.saveFirstPage(
      '',
      PageSlice(items: [_item('1'), _item('2')], total: 2),
      now,
    );
    await dao.saveFirstPage('', PageSlice(items: [_item('3')], total: 1), now);
    expect((await dao.readFirstPage(''))!.items.map((i) => i.id), ['3']);
  });

  test('only the 20 most recent queries are kept', () async {
    for (var i = 0; i < 21; i++) {
      await dao.saveFirstPage(
        'q=$i',
        PageSlice(items: [_item('$i')], total: 1),
        now.add(Duration(minutes: i)),
      );
    }
    expect(await dao.readFirstPage('q=0'), isNull);
    expect(await dao.readFirstPage('q=1'), isNotNull);
    expect(await dao.readFirstPage('q=20'), isNotNull);
  });

  test('old rows that no list uses are pruned when a page is saved', () async {
    await dao.saveItem(_item('old'), now.subtract(const Duration(days: 8)));
    await dao.saveFirstPage(
      'a',
      PageSlice(items: [_item('kept')], total: 1),
      now.subtract(const Duration(days: 8)),
    );
    await dao.saveFirstPage(
      'b',
      PageSlice(items: [_item('new')], total: 1),
      now,
    );

    expect(await dao.readItem('old'), isNull);
    expect(await dao.readItem('kept'), isNotNull);
  });

  test('watchItem follows saves and deletes', () async {
    final events = <String?>[];
    final sub = dao.watchItem('1').listen((row) => events.add(row?.item.name));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await dao.saveItem(_item('1', name: 'A'), now);
    await pumpEventQueue();
    await dao.saveItem(_item('1', name: 'B'), now);
    await pumpEventQueue();
    await dao.deleteItem('1');
    await pumpEventQueue();

    expect(events, [null, 'A', 'B', null]);
  });

  test('deleting an item removes it from cached pages', () async {
    await dao.saveFirstPage(
      '',
      PageSlice(items: [_item('1'), _item('2')], total: 2),
      now,
    );
    await dao.deleteItem('1');
    expect((await dao.readFirstPage(''))!.items.map((i) => i.id), ['2']);
  });

  test('clearListOrders forgets every page but keeps the rows', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1')], total: 1), now);
    await dao.clearListOrders();
    expect(await dao.readFirstPage(''), isNull);
    expect(await dao.readItem('1'), isNotNull);
  });

  test('wipeUserData empties the Items tables', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1')], total: 1), now);
    await database.wipeUserData();
    expect(await dao.readFirstPage(''), isNull);
    expect(await dao.readItem('1'), isNull);
  });
}
