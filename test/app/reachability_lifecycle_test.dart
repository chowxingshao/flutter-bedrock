import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingReachability extends ReachabilityConnectivityService {
  _RecordingReachability()
    : super(
        interface: const AssumeOnlineConnectivityService(),
        probe: () async => true,
      );

  final calls = <String>[];

  @override
  void pause() {
    calls.add('pause');
    super.pause();
  }

  @override
  void resume() {
    calls.add('resume');
    super.resume();
  }
}

void main() {
  testWidgets('App pauses the reachability check in the background and '
      'resumes it on return', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const AppScaffold(title: 'Probe', body: Text('probe')),
        ),
      ],
    );
    addTearDown(router.dispose);
    final reachability = _RecordingReachability();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
          connectivityServiceProvider.overrideWithValue(reachability),
        ],
        child: const App(),
      ),
    );
    await tester.pump();
    expect(reachability.calls, isEmpty);

    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(reachability.calls, ['pause']);

    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    expect(reachability.calls, ['pause', 'resume']);

    // Awaiting dispose under the test's fake clock would hang.
    await tester.runAsync(reachability.dispose);
  });
}
