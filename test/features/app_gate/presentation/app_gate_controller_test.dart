import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_store.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/app_gate_fakes.dart';
import '../../../support/fakes.dart';

/// A repository that throws instead of returning a [Failure] (a future
/// remote-config source might).
class _ThrowingRepository implements VersionPolicyRepository {
  int calls = 0;

  @override
  FutureResult<VersionPolicy> fetch() async {
    calls++;
    throw StateError('remote config exploded');
  }
}

/// A store whose policy write fails (disk full, plugin error).
class _FailingWriteStore extends VersionPolicyStore {
  _FailingWriteStore(super._store);

  @override
  Future<void> writePolicy(VersionPolicy policy) async =>
      throw StateError('disk full');
}

class _Capture implements LogTransport {
  final entries = <LogEntry>[];

  @override
  LogLevel get minLevel => LogLevel.debug;

  @override
  void log(LogEntry entry) => entries.add(entry);
}

void main() {
  late KeyValueStore kv;
  var now = DateTime(2026, 12, 8, 9);

  Future<ProviderContainer> start(
    VersionPolicyRepository repository, {
    Map<String, Object> stored = const {},
    String version = '1.0.0',
    bool failingWrites = false,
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
        if (failingWrites)
          versionPolicyStoreProvider.overrideWithValue(_FailingWriteStore(kv)),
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

  test('a failed check logs the type and status only', () async {
    final capture = _Capture();
    addTearDown(fakeLogger.addTransport(capture));
    await start(
      FakePolicyRepository(
        const Failure(
          ServerException(
            'GET https://api.example.com/app/version-policy failed',
            statusCode: 502,
          ),
        ),
      ),
    );
    await pumpEventQueue();
    final warning = capture.entries.singleWhere(
      (e) => e.message.startsWith('App gate check failed'),
    );
    expect(warning.level, LogLevel.warning);
    expect(warning.context, {'error': 'ServerException', 'status': '502'});
    expect(warning.errorMessage, isNull);
  });

  test(
    'a throwing repository counts as a failure and never sticks checking',
    () async {
      final repo = _ThrowingRepository();
      final c = await start(
        repo,
        stored: {
          PrefKeys.appGatePolicy:
              '{"minimumVersion":"0.0.0",'
              '"recommendedVersion":"0.0.0","maintenance":true}',
        },
      );
      await pumpEventQueue();
      expect(repo.calls, 1);
      expect(c.read(appGateProvider).checking, isFalse);
      expect(gate(c), const GateMaintenance());

      // Retry completes normally: no error escapes to the caller.
      await c.read(appGateProvider.notifier).retry();
      expect(repo.calls, 2);
      expect(c.read(appGateProvider).checking, isFalse);
      expect(gate(c), const GateMaintenance());
    },
  );

  test('a failed policy write still applies the new policy', () async {
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    final c = await start(repo, failingWrites: true);
    await pumpEventQueue();
    expect(c.read(appGateProvider).checking, isFalse);
    expect(gate(c), const GateMaintenance());

    repo.result = Success(policy());
    await c.read(appGateProvider.notifier).retry();
    expect(c.read(appGateProvider).checking, isFalse);
    expect(gate(c), const GateOpen());
  });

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
