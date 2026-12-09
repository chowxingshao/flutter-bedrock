import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_gate_fakes.dart';

void main() {
  test('lastCheckedAt is the time the last check started', () async {
    SharedPreferences.setMockInitialValues({});
    final kv = await KeyValueStore.create();
    final fixed = DateTime(2026, 12, 9, 11);
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        ...gateOverrides(
          repository: FakePolicyRepository(Success(policy())),
          clock: () => fixed,
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(appGateProvider, (_, _) {});

    await container.read(appGateProvider.notifier).retry();

    expect(container.read(appGateProvider.notifier).lastCheckedAt, fixed);
  });
}
