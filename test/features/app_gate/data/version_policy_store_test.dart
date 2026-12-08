import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_store.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<(VersionPolicyStore, KeyValueStore)> create([
    Map<String, Object> values = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    final kv = await KeyValueStore.create();
    return (VersionPolicyStore(kv), kv);
  }

  test('nothing stored reads as null', () async {
    final (store, _) = await create();
    expect(store.readPolicy(), isNull);
    expect(store.readDismissed(), isNull);
  });

  test('round-trips the policy and the dismissed version', () async {
    final (store, _) = await create();
    await store.writePolicy(
      VersionPolicy(
        minimum: const AppVersion(1, 0, 0),
        recommended: const AppVersion(1, 2, 0),
        maintenance: true,
        storeUrl: Uri.parse('https://example.com/app'),
      ),
    );
    await store.writeDismissed(const AppVersion(1, 2, 0));
    final policy = store.readPolicy()!;
    expect(policy.recommended, const AppVersion(1, 2, 0));
    expect(policy.maintenance, isTrue);
    expect(policy.storeUrl, Uri.parse('https://example.com/app'));
    expect(store.readDismissed(), const AppVersion(1, 2, 0));
  });

  test('a corrupt stored policy is removed and reads as null', () async {
    for (final raw in ['{not json', '{"minimumVersion":"1"}', '[1,2]']) {
      final (store, kv) = await create({PrefKeys.appGatePolicy: raw});
      expect(store.readPolicy(), isNull, reason: raw);
      await pumpEventQueue();
      expect(kv.getString(PrefKeys.appGatePolicy), isNull, reason: raw);
    }
  });
}
