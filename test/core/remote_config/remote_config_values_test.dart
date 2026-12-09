import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements RemoteConfigSource {
  @override
  Future<Map<String, Object?>> fetch() async => {'a': true, 'b': 3};
}

void main() {
  test('the disabled config has no values and no fetch time', () {
    const config = DefaultsRemoteConfig();
    expect(config.values, isEmpty);
    expect(config.lastFetchedAt, isNull);
  });

  test('the cached config exposes its values and fetch time', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final fetchedAt = DateTime.utc(2026, 12, 9, 8, 30);
    final config = CachedRemoteConfig(
      store: store,
      logger: AppLogger(),
      source: _Source(),
      refreshInterval: const Duration(hours: 1),
      now: () => fetchedAt,
    );
    expect(config.values, isEmpty);
    expect(config.lastFetchedAt, isNull);
    await config.refresh(force: true);
    expect(config.values, {'a': true, 'b': 3});
    expect(() => config.values['c'] = 1, throwsUnsupportedError);
    expect(config.lastFetchedAt, fetchedAt);
    await config.dispose();
  });
}
