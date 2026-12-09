import 'dart:async';

import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Dev: reset demo": every mock simulation back to normal, then re-check.
/// Used by the blocking gate screens and the debug drawer. No-op without a
/// mock backend.
void resetDemo(WidgetRef ref) {
  final backend = ref.read(mockBackendProvider);
  if (backend == null) return;
  backend
    ..gateScenario = GateScenario.normal
    ..resetRemoteConfig();
  unawaited(ref.read(remoteConfigProvider).refresh(force: true));
  ref.read(mockDioAdapterProvider)?.scenario = MockScenario.normal;
  unawaited(ref.read(reachabilityProvider)?.checkNow());
  if (ref.read(appGatesEnabledProvider)) {
    unawaited(ref.read(appGateProvider.notifier).retry());
  }
}
