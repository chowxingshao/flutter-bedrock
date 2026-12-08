import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/force_update_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/screens/maintenance_screen.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/widgets/update_prompt.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
  Future<GoRouter> pumpGate(
    WidgetTester tester,
    VersionPolicyRepository repo, {
    bool pushItem = true,
    Uri? fallbackStoreUrl,
    MockBackend? backend,
    DateTime Function()? clock,
  }) async {
    final router = await pumpRouter(
      tester,
      Routes.home,
      overrides: [
        ...gateOverrides(
          repository: repo,
          fallbackStoreUrl: fallbackStoreUrl,
          clock: clock,
        ),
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
    return router;
  }

  AppGateController gateController(WidgetTester tester) =>
      ProviderScope.containerOf(
        tester.element(find.byType(App)),
      ).read(appGateProvider.notifier);

  /// The update prompt, on screen or under a gate screen.
  Finder updatePrompt() => find.byType(UpdatePromptDialog, skipOffstage: false);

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

  testWidgets(
    'cold start offline with a stored force-update policy: back exits',
    (tester) async {
      // The gate blocks from the very first build, before the router has
      // registered its own back callback.
      final router = await pumpRouter(
        tester,
        Routes.home,
        preferences: {
          PrefKeys.appGatePolicy:
              '{"minimumVersion":"9.0.0",'
              '"recommendedVersion":"9.0.0","maintenance":false}',
        },
        overrides: gateOverrides(
          repository: FakePolicyRepository(
            const Failure(NetworkException('offline')),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ForceUpdateScreen), findsOneWidget);

      unawaited(router.push(Routes.itemPath('1')));
      await tester.pumpAndSettle();
      expect(find.byType(ForceUpdateScreen), findsOneWidget);
      expect(
        find.byType(ItemDetailScreen, skipOffstage: false),
        findsOneWidget,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(exits, 1);
      expect(
        find.byType(ItemDetailScreen, skipOffstage: false),
        findsOneWidget,
        reason: 'the hidden page was not popped',
      );
    },
  );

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

  testWidgets(
    'a blocking state closes the open prompt without storing a dismissal',
    (tester) async {
      final repo = FakePolicyRepository(
        Success(policy(rec: '2.0.0', store: store)),
      );
      await pumpGate(tester, repo, pushItem: false);
      expect(updatePrompt(), findsOneWidget);

      repo.result = Success(policy(maintenance: true));
      unawaited(gateController(tester).retry());
      await tester.pumpAndSettle();
      expect(updatePrompt(), findsNothing);
      expect(find.byType(MaintenanceScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrefKeys.appGateDismissed), isNull);
    },
  );

  testWidgets('closing the prompt on block keeps a page opened over it', (
    tester,
  ) async {
    final repo = FakePolicyRepository(
      Success(policy(rec: '2.0.0', store: store)),
    );
    final router = await pumpGate(tester, repo, pushItem: false);
    expect(updatePrompt(), findsOneWidget);
    // A deep link (for example) opens a page above the prompt.
    unawaited(router.push(Routes.itemPath('1')));
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailScreen), findsOneWidget);

    repo.result = Success(policy(maintenance: true));
    unawaited(gateController(tester).retry());
    await tester.pumpAndSettle();
    expect(updatePrompt(), findsNothing);
    expect(
      find.byType(ItemDetailScreen, skipOffstage: false),
      findsOneWidget,
      reason: 'only the prompt is removed, not the page on top',
    );
  });

  testWidgets('a gate that blocks before the prompt shows skips it, and a '
      'later update-available still shows it', (tester) async {
    final repo = ScriptedPolicyRepository();
    await pumpGate(tester, repo, pushItem: false);
    final controller = gateController(tester);

    // Update available, then blocking, both before the next frame.
    repo.pending.single.complete(Success(policy(rec: '2.0.0', store: store)));
    await tester.idle();
    expect(controller.state.gate, isA<GateUpdateAvailable>());
    unawaited(controller.retry());
    repo.pending.last.complete(Success(policy(maintenance: true)));
    await tester.idle();
    await tester.pumpAndSettle();
    expect(find.byType(MaintenanceScreen), findsOneWidget);
    expect(updatePrompt(), findsNothing);

    unawaited(controller.retry());
    repo.pending.last.complete(Success(policy(rec: '2.0.0', store: store)));
    await tester.idle();
    await tester.pumpAndSettle();
    expect(find.byType(MaintenanceScreen), findsNothing);
    expect(updatePrompt(), findsOneWidget);
  });

  testWidgets('the router under a gate screen cannot take focus', (
    tester,
  ) async {
    final repo = FakePolicyRepository(Success(policy()));
    await pumpGate(tester, repo);
    final page = FocusScope.of(tester.element(find.byType(ItemDetailScreen)));

    repo.result = Success(policy(maintenance: true));
    unawaited(gateController(tester).retry());
    await tester.pumpAndSettle();
    expect(find.byType(MaintenanceScreen), findsOneWidget);
    expect(page.hasFocus, isFalse);
    page.requestFocus();
    await tester.pump();
    expect(page.hasFocus, isFalse);
  });

  testWidgets('a resume re-checks through the controller', (tester) async {
    var now = DateTime(2026, 12, 8, 9);
    final repo = FakePolicyRepository(Success(policy()));
    await pumpGate(tester, repo, pushItem: false, clock: () => now);
    expect(repo.calls, 1);

    now = now.add(AppGateController.resumeInterval);
    // Background and back, one legal step at a time.
    const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();
    expect(repo.calls, 2);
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
    final backend = MockBackend()
      ..gateScenario = GateScenario.maintenance
      ..remoteConfig['items_create_enabled'] = false;
    final repo = FakePolicyRepository(Success(policy(maintenance: true)));
    await pumpGate(tester, repo, backend: backend);
    repo.result = Success(policy());
    await tester.tap(find.text('Dev: reset demo'));
    await tester.pumpAndSettle();
    expect(backend.gateScenario, GateScenario.normal);
    expect(backend.remoteConfig, MockBackend.defaultRemoteConfig);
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
