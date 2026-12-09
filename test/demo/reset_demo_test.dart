import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/demo/reset_demo.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

class _RecordingRemoteConfig implements RemoteConfig {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Map<String, Object?> get values => const {};

  @override
  DateTime? get lastFetchedAt => null;

  @override
  Future<void> start() async {}

  @override
  Future<void> onResume() async {}

  @override
  Future<void> refresh({bool force = false}) async =>
      calls.add('refresh force=$force');
}

Future<WidgetRef> _pump(WidgetTester tester, List<Override> overrides) async {
  late WidgetRef captured;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: Consumer(
        builder: (context, ref, _) {
          captured = ref;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  testWidgets('resets every simulation and re-checks', (tester) async {
    final backend = MockBackend()
      ..gateScenario = GateScenario.maintenance
      ..remoteConfig[ItemsConfig.createEnabled.name] = false;
    final adapter = MockDioAdapter(backend)..scenario = MockScenario.offline;
    final config = _RecordingRemoteConfig();
    final ref = await _pump(tester, [
      mockBackendProvider.overrideWithValue(backend),
      mockDioAdapterProvider.overrideWithValue(adapter),
      remoteConfigProvider.overrideWithValue(config),
      reachabilityProvider.overrideWithValue(null),
      appGatesEnabledProvider.overrideWithValue(false),
    ]);

    resetDemo(ref);

    expect(backend.gateScenario, GateScenario.normal);
    expect(adapter.scenario, MockScenario.normal);
    expect(backend.remoteConfig, MockBackend.defaultRemoteConfig);
    expect(config.calls, ['refresh force=true']);
  });

  testWidgets('does nothing without a mock backend', (tester) async {
    final config = _RecordingRemoteConfig();
    final ref = await _pump(tester, [
      mockBackendProvider.overrideWithValue(null),
      mockDioAdapterProvider.overrideWithValue(null),
      remoteConfigProvider.overrideWithValue(config),
      reachabilityProvider.overrideWithValue(null),
      appGatesEnabledProvider.overrideWithValue(false),
    ]);

    resetDemo(ref);

    expect(tester.takeException(), isNull);
    expect(config.calls, isEmpty);
  });
}
