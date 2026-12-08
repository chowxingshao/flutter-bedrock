import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/force_update_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/maintenance_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/store_launcher.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/app_gate_fakes.dart';
import '../../../support/pump_router.dart';

void main() {
  const store = 'https://example.com/store';
  final launched = <Uri>[];
  var exits = 0;

  setUp(() {
    launched.clear();
    exits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// Pumps the app at Home with gates on, then pushes an item page over Home,
  /// so back has something to pop: exiting the app and popping the page are
  /// then distinguishable.
  Future<void> pumpGate(
    WidgetTester tester,
    FakePolicyRepository repo, {
    bool pushItem = true,
    Uri? fallbackStoreUrl,
    MockBackend? backend,
  }) async {
    final router = await pumpRouter(
      tester,
      Routes.home,
      overrides: [
        ...gateOverrides(repository: repo, fallbackStoreUrl: fallbackStoreUrl),
        storeLauncherProvider.overrideWithValue(
          (uri) async => launched.add(uri),
        ),
        mockBackendProvider.overrideWithValue(backend),
      ],
    );
    if (pushItem) {
      unawaited(router.push(Routes.itemPath('1')));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('force update covers the app and back exits instead', (
    tester,
  ) async {
    await pumpGate(
      tester,
      FakePolicyRepository(Success(policy(min: '2.0.0', store: store))),
    );
    expect(find.byType(ForceUpdateScreen), findsOneWidget);
    expect(find.byType(ItemDetailScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(ItemDetailScreen), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(exits, 1);
    expect(
      find.byType(ItemDetailScreen, skipOffstage: false),
      findsOneWidget,
      reason: 'the hidden page was not popped',
    );

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(launched, [Uri.parse(store)]);
  });

  testWidgets('force update without a store link hides the button', (
    tester,
  ) async {
    await pumpGate(tester, FakePolicyRepository(Success(policy(min: '2.0.0'))));
    expect(find.byType(ForceUpdateScreen), findsOneWidget);
    expect(find.text('Update'), findsNothing);
    expect(
      find.textContaining('Update from your app store'),
      findsOneWidget,
    );
  });

  testWidgets('maintenance, then Retry, returns to the same page', (
    tester,
  ) async {
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    await pumpGate(tester, repo);
    expect(find.byType(MaintenanceScreen), findsOneWidget);

    repo.result = Success(policy());
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(MaintenanceScreen), findsNothing);
    expect(find.byType(ItemDetailScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(exits, 0, reason: 'back belongs to the router again');
    expect(find.byType(ItemDetailScreen), findsNothing);
  });

  testWidgets('update prompt: once, Later remembered', (tester) async {
    final repo = FakePolicyRepository(
      Success(policy(rec: '2.0.0', store: store)),
    );
    await pumpGate(tester, repo, pushItem: false);
    expect(
      find.text(
        'A newer version is ready with the latest fixes and improvements.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.appGateDismissed), '2.0.0');
  });

  testWidgets('update prompt: Update opens the store and does not dismiss', (
    tester,
  ) async {
    final repo = FakePolicyRepository(
      Success(policy(rec: '2.0.0', store: store)),
    );
    await pumpGate(tester, repo, pushItem: false);
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(launched, [Uri.parse(store)]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.appGateDismissed), isNull);
  });

  testWidgets('Reset demo appears only with the mock backend', (tester) async {
    await pumpGate(
      tester,
      FakePolicyRepository(Success(policy(maintenance: true))),
    );
    expect(find.text('Dev: reset demo'), findsNothing);
  });

  testWidgets('Reset demo sets the scenario back to normal and re-checks', (
    tester,
  ) async {
    final backend = MockBackend()..gateScenario = GateScenario.maintenance;
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    await pumpGate(tester, repo, backend: backend);
    repo.result = Success(policy());
    await tester.tap(find.text('Dev: reset demo'));
    await tester.pumpAndSettle();
    expect(backend.gateScenario, GateScenario.normal);
    expect(find.byType(MaintenanceScreen), findsNothing);
  });

  testWidgets('flag off: no request and no gate', (tester) async {
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    await pumpRouter(
      tester,
      Routes.itemPath('1'),
      overrides: [versionPolicyRepositoryProvider.overrideWithValue(repo)],
    );
    expect(repo.calls, 0);
    expect(find.byType(MaintenanceScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.appGatePolicy), isNull);
  });

  testWidgets('gate screens fit a landscape phone at 2x text', (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpGate(
      tester,
      FakePolicyRepository(Success(policy(min: '2.0.0', store: store))),
      backend: MockBackend(),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(ForceUpdateScreen), findsOneWidget);
  });
}
