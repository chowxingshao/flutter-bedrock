import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ints round-trip and a missing int is null', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    expect(store.getInt('count'), isNull);
    await store.setInt('count', 4);
    expect(store.getInt('count'), 4);
  });
}
