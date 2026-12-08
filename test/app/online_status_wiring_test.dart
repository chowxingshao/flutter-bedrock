import 'dart:async';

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

class _OfflineConnectivity implements ConnectivityService {
  @override
  Future<bool> isOnline() async => false;
  @override
  Stream<bool> get onlineChanges => const Stream<bool>.empty();
}

void main() {
  testWidgets('App shows the offline banner once the grace period passes', (
    tester,
  ) async {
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
          connectivityServiceProvider.overrideWithValue(
            _OfflineConnectivity(),
          ),
        ],
        child: const App(),
      ),
    );
    await tester.pump();
    const message = "You're offline. Some things may not load.";
    expect(find.text(message), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(message), findsOneWidget);
  });

  testWidgets('an unreachable backend on an up interface shows the banner', (
    tester,
  ) async {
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
    final reachability = ReachabilityConnectivityService(
      interface: const AssumeOnlineConnectivityService(),
      probe: () async => false,
    );
    addTearDown(reachability.dispose);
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
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(
      find.text("You're offline. Some things may not load."),
      findsOneWidget,
    );
    // Leave no backoff timer pending at the end of the test.
    await tester.runAsync(reachability.dispose);
  });
}
