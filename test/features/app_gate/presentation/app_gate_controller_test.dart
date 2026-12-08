import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_store.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/app_gate_fakes.dart';

void main() {
  late KeyValueStore kv;
  var now = DateTime(2026, 12, 8, 9);

  Future<ProviderContainer> start(
    VersionPolicyRepository repository, {
    Map<String, Object> stored = const {},
    String version = '1.0.0',
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    kv = await KeyValueStore.create();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        ...gateOverrides(
          repository: repository,
          version: version,
          clock: () => now,
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(appGateProvider, (_, _) {});
    return container;
  }

  GateState gate(ProviderContainer c) => c.read(appGateProvider).gate;

  setUp(() => now = DateTime(2026, 12, 8, 9));

  test(
    'nothing stored: open first, then the fetched policy is stored',
    () async {
      final repo = FakePolicyRepository(Success(policy(rec: '2.0.0')));
      final c = await start(repo);
      expect(gate(c), const GateOpen());
      await pumpEventQueue();
      expect(gate(c), isA<GateUpdateAvailable>());
      expect(
        VersionPolicyStore(kv).readPolicy()!.recommended,
        const AppVersion(2, 0, 0),
      );
      expect(repo.calls, 1);
    },
  );

  test('a stored blocking policy applies before the network answers', () async {
    final repo = ScriptedPolicyRepository();
    final c = await start(
      repo,
      stored: {
        PrefKeys.appGatePolicy:
            '{"minimumVersion":"9.0.0",'
            '"recommendedVersion":"9.0.0","maintenance":false}',
      },
    );
    expect(gate(c), isA<GateForceUpdate>());
    await pumpEventQueue();
    repo.pending.single.complete(Success(policy()));
    await pumpEventQueue();
    expect(gate(c), const GateOpen());
  });

  test(
    'a failed check keeps the last known state and stores nothing',
    () async {
      final repo = FakePolicyRepository(
        const Failure(NetworkException('offline')),
      );
      final c = await start(
        repo,
        stored: {
          PrefKeys.appGatePolicy:
              '{"minimumVersion":"0.0.0",'
              '"recommendedVersion":"0.0.0","maintenance":true}',
        },
      );
      await pumpEventQueue();
      expect(gate(c), const GateMaintenance());

      final fresh = await start(
        FakePolicyRepository(const Failure(NetworkException('offline'))),
      );
      await pumpEventQueue();
      expect(gate(fresh), const GateOpen());
      expect(kv.getString(PrefKeys.appGatePolicy), isNull);
    },
  );

  test('resume is throttled while open', () async {
    final repo = FakePolicyRepository(Success(policy()));
    final c = await start(repo);
    await pumpEventQueue();
    expect(repo.calls, 1);
    await c.read(appGateProvider.notifier).onResume();
    expect(repo.calls, 1);
    now = now.add(const Duration(minutes: 5));
    await c.read(appGateProvider.notifier).onResume();
    expect(repo.calls, 2);
  });

  test('resume always re-checks while blocked', () async {
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    final c = await start(repo);
    await pumpEventQueue();
    expect(gate(c), const GateMaintenance());
    await c.read(appGateProvider.notifier).onResume();
    expect(repo.calls, 2);
  });

  test('retry reports checking until it answers', () async {
    final repo = ScriptedPolicyRepository();
    final c = await start(repo);
    await pumpEventQueue();
    repo.pending.single.complete(Success(policy(maintenance: true)));
    await pumpEventQueue();
    final retry = c.read(appGateProvider.notifier).retry();
    expect(c.read(appGateProvider).checking, isTrue);
    repo.pending.last.complete(Success(policy()));
    await retry;
    expect(c.read(appGateProvider).checking, isFalse);
    expect(gate(c), const GateOpen());
  });

  test('a resume during a check joins it', () async {
    final repo = ScriptedPolicyRepository();
    final c = await start(repo);
    await pumpEventQueue();
    // Past the throttle, so the resume is due and must join, not skip.
    now = now.add(const Duration(minutes: 6));
    final resume = c.read(appGateProvider.notifier).onResume();
    expect(repo.pending, hasLength(1));
    repo.pending.single.complete(Success(policy()));
    await resume;
    expect(gate(c), const GateOpen());
  });

  test('a newer check wins over an older, slower one', () async {
    final repo = ScriptedPolicyRepository();
    final c = await start(repo);
    await pumpEventQueue();
    final retry = c.read(appGateProvider.notifier).retry();
    repo.pending[1].complete(Success(policy()));
    await retry;
    repo.pending[0].complete(Success(policy(maintenance: true)));
    await pumpEventQueue();
    expect(gate(c), const GateOpen());
  });

  test('Later is remembered per recommended version', () async {
    final repo = FakePolicyRepository(Success(policy(rec: '2.0.0')));
    final c = await start(repo);
    await pumpEventQueue();
    await c.read(appGateProvider.notifier).dismissUpdate();
    expect(gate(c), const GateOpen());
    expect(kv.getString(PrefKeys.appGateDismissed), '2.0.0');

    repo.result = Success(policy(rec: '2.1.0'));
    await c.read(appGateProvider.notifier).retry();
    expect(gate(c), isA<GateUpdateAvailable>());
  });

  test('an unknown installed version never blocks', () async {
    final repo = FakePolicyRepository(Success(policy(min: '9.0.0')));
    final c = await start(repo, version: '');
    await pumpEventQueue();
    expect(gate(c), const GateOpen());
  });
}
