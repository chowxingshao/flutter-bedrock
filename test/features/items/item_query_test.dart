import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = ItemQuery.codec;

  test('the default query encodes to no params', () {
    expect(codec.encode(const ItemQuery()), isEmpty);
  });

  test('round-trips search and status', () {
    const query = ItemQuery(search: 'desk lamp', status: 'archived');
    expect(codec.encode(query), {'q': 'desk lamp', 'status': 'archived'});
    expect(codec.decode(codec.encode(query)), query);
  });

  test('invalid and missing values fall back to defaults', () {
    expect(codec.decode(const {'status': 'bogus'}), const ItemQuery());
    expect(
      codec.decode(const {'q': '  lamp  '}),
      const ItemQuery(search: 'lamp'),
    );
    expect(codec.decode(const {}), const ItemQuery());
  });

  test('queries are equal by value', () {
    expect(const ItemQuery(search: 'a'), const ItemQuery(search: 'a'));
    expect(
      const ItemQuery(search: 'a').hashCode,
      const ItemQuery(search: 'a').hashCode,
    );
    expect(const ItemQuery(search: 'a'), isNot(const ItemQuery(search: 'b')));
  });

  test('toParameters adds paging', () {
    expect(
      const ItemQuery(
        search: 'x',
        status: 'active',
      ).toParameters(page: 2, pageSize: 20),
      {'search': 'x', 'status': 'active', 'page': 2, 'pageSize': 20},
    );
  });
}
