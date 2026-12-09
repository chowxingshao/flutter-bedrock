import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/composition/auth_composition.dart';
import 'package:flutter_bedrock/app/composition/database_composition.dart';
import 'package:flutter_bedrock/app/composition/debug_composition.dart';
import 'package:flutter_bedrock/app/composition/product_services.dart';
import 'package:flutter_bedrock/app/composition/security_composition.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_drawer.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<Future<void> Function()> launch(
    WidgetTester tester, {
    bool auth = false,
    bool database = false,
    bool wipeDatabase = true,
    MockScenario scenario = MockScenario.normal,
    List<Override> overrides = const [],
  }) async {
    final env = await Env.load(
      Flavor.dev,
      overrides: {'ENABLE_AUTH': '$auth', 'ENABLE_DATABASE': '$database'},
    );
    final backend = MockBackend(requireAuth: auth);
    final adapter = MockDioAdapter(backend, scenario: scenario);
    await configureDependencies(env, adapter: adapter);
    registerDebugTools(env);
    getIt
      ..registerSingleton(backend)
      ..registerSingleton(adapter);
    final store = getIt<KeyValueStore>();
    // Start every flow from a clean gate: no stored policy or dismissal.
    await store.remove(PrefKeys.appGatePolicy);
    await store.remove(PrefKeys.appGateDismissed);
    // Product services start every flow clean too: no consent choice,
    // cached config or review counts from an earlier flow.
    for (final key in [
      PrefKeys.analyticsConsent,
      PrefKeys.remoteConfigValues,
      PrefKeys.remoteConfigFetchedAt,
      PrefKeys.reviewFirstSeen,
      PrefKeys.reviewSignificantEvents,
      PrefKeys.reviewLastRequested,
      DebugPrefKeys.apiMode,
      DebugPrefKeys.buttonPosition,
    ]) {
      await store.remove(key);
    }
    await registerProductServices(
      env: env,
      logger: getIt<AppLogger>(),
      store: store,
      api: getIt<BaseApi>(),
    );
    // Same path as bootstrap. Pinning stays off in .env.dev (mock transport).
    final privacyMode = await enablePrivacyScreen(
      env,
      logger: getIt<AppLogger>(),
    );
    await composeDatabase(
      enabled: env.capabilities.database,
      authEnabled: auth,
      session: getIt<SessionManager>(),
      store: store,
      logger: getIt<AppLogger>(),
    );
    if (database && wipeDatabase) await getIt<AppDatabase>().wipeUserData();
    final oldLocale = store.getString(PrefKeys.localeCode);
    final oldTheme = store.getString(ThemeModeController.preferenceKey);
    await store.setString(PrefKeys.localeCode, 'en');
    await store.setString(ThemeModeController.preferenceKey, 'system');
    final repository = await composeAuth(
      authEnabled: auth,
      restoreSession: auth,
      api: getIt<BaseApi>(),
      session: getIt<SessionManager>(),
      bridge: getIt<SessionRefreshBridge>(),
    );
    var closed = false;
    Future<void> shutdown() async {
      if (closed) return;
      closed = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      if (oldLocale == null) {
        await store.remove(PrefKeys.localeCode);
      } else {
        await store.setString(PrefKeys.localeCode, oldLocale);
      }
      if (oldTheme == null) {
        await store.remove(ThemeModeController.preferenceKey);
      } else {
        await store.setString(ThemeModeController.preferenceKey, oldTheme);
      }
      if (auth) await getIt<SessionManager>().signOut();
      await disposeDependencies();
    }

    addTearDown(shutdown);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          privacyScreenModeProvider.overrideWithValue(privacyMode),
          ...overrides,
          if (repository != null)
            authRepositoryProvider.overrideWithValue(repository),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    return shutdown;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openDebugAction(WidgetTester tester) async {
    await tap(tester, find.byKey(debugDrawerButtonKey));
    await tap(tester, find.text('Actions'));
  }

  Future<void> closeDebugDrawer(WidgetTester tester) async {
    await tap(tester, find.byKey(debugDrawerCloseKey));
  }

  /// The [Switch] inside the [AppSwitch] labelled [label]. Tap the Switch
  /// itself: the centre of an AppSwitch row is its label.
  Finder switchLabelled(String label) => find.descendant(
    of: find.widgetWithText(AppSwitch, label),
    matching: find.byType(Switch),
  );

  /// Pumps until [finder] matches (or [gone]: stops matching); the gate check
  /// is a real async request that pumpAndSettle alone does not wait for.
  Future<void> settleOn(
    WidgetTester tester,
    Finder finder, {
    bool gone = false,
  }) async {
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isEmpty == gone) break;
    }
    await tester.pumpAndSettle();
  }

  testWidgets('mobile CRUD validation appearance and locale', (tester) async {
    await launch(tester);
    // .env.dev turns the privacy screen on; the CI emulator (API 35) and any
    // Android 13+ device use the native Recents protection.
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(App)),
      ).read(privacyScreenModeProvider),
      PrivacyScreenMode.native,
    );
    expect(find.text('Desk lamp'), findsOneWidget);
    await tap(tester, find.text('New item'));
    await tap(tester, find.text('Save'));
    expect(
      find.text('Enter a name between 1 and 120 characters'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byType(TextFormField).first,
      'Integration item',
    );
    await tap(tester, find.text('Save'));
    expect(find.text('Integration item'), findsOneWidget);
    await tap(tester, find.text('Integration item'));
    await tap(tester, find.text('Edit item'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'Integration edited',
    );
    await tap(tester, find.text('Save'));
    expect(find.text('Integration edited'), findsOneWidget);
    await tap(tester, find.text('Delete'));
    await tap(tester, find.text('Delete').last);
    expect(find.text('Integration edited'), findsNothing);
    await tap(tester, find.text('Settings'));
    await tap(
      tester,
      find.byWidgetPredicate(
        (widget) => widget is AppDropdownField<ThemeMode>,
      ),
    );
    await tap(tester, find.text('Dark').last);
    expect(
      Theme.of(tester.element(find.text('Settings').first)).brightness,
      Brightness.dark,
    );
    await tap(
      tester,
      find.byWidgetPredicate(
        (widget) => widget is AppDropdownField<String>,
      ),
    );
    await tap(tester, find.text('Chinese').last);
    expect(find.text('设置'), findsWidgets);
  });
  testWidgets('optional demo auth protects writes and restores navigation', (
    tester,
  ) async {
    await launch(tester, auth: true);
    await tap(tester, find.text('New item'));
    expect(find.text('Sign in'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'viewer@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));
    expect(
      find.text('You do not have permission to change items.'),
      findsOneWidget,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    container.read(goRouterProvider).go('/settings');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Sign out'));
    // Sign-out finishes off-frame (logout request, secure-storage wipe), so
    // pumpAndSettle can return before the button reads "Sign in" again.
    await settleOn(tester, find.text('Sign in'));
    await tap(tester, find.text('Sign in'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));
    await tap(tester, find.text('New item'));
    expect(find.text('Save'), findsOneWidget);
  });
  testWidgets('an expired access token is renewed without leaving the page', (
    tester,
  ) async {
    await launch(tester, auth: true);
    await tap(tester, find.text('New item'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));
    expect(find.text('Save'), findsOneWidget);

    getIt<MockBackend>().expireAccessTokens();
    await tester.enterText(find.byType(TextFormField).first, 'Renewed lamp');
    await tap(tester, find.text('Save'));

    expect(find.text('Sign in'), findsNothing);
    expect(find.text('Save'), findsNothing);
    expect(
      find.text('Could not complete this request. Please try again.'),
      findsNothing,
    );
    expect(find.text('Renewed lamp'), findsWidgets);
  });

  testWidgets('a refused renewal lands on login with the notice', (
    tester,
  ) async {
    await launch(tester, auth: true);
    await tap(tester, find.text('New item'));
    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tap(tester, find.text('Sign in'));

    getIt<MockBackend>().expireAllSessions();
    await tester.enterText(find.byType(TextFormField).first, 'Never saved');
    await tap(tester, find.text('Save'));

    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsOneWidget,
    );
  });

  testWidgets('cached Items open offline with the saved-data notice', (
    tester,
  ) async {
    final shutdown = await launch(tester, database: true);
    expect(find.text('Desk lamp'), findsOneWidget);
    await shutdown();

    await launch(
      tester,
      database: true,
      wipeDatabase: false,
      scenario: MockScenario.offline,
      // Make the saved page stale, so the app tries the network, fails, and
      // says it is showing saved data.
      overrides: [
        itemsFreshnessProvider.overrideWithValue(
          FreshnessPolicy(
            maxAge: Duration.zero,
            maxStale: const Duration(days: 7),
          ),
        ),
      ],
    );
    expect(find.text('Desk lamp'), findsOneWidget);
    // The background fetch runs in real time; give it a moment to fail.
    for (var i = 0; i < 20; i++) {
      if (find
          .textContaining('Showing saved data from')
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
  });

  testWidgets('app gates: maintenance covers the app; Later dismisses', (
    tester,
  ) async {
    await launch(tester);
    final simulator = find.byWidgetPredicate(
      (widget) => widget is AppDropdownField<GateScenario>,
    );
    Future<void> simulate(String label) async {
      await openDebugAction(tester);
      await tap(tester, simulator);
      await tap(tester, find.text(label).last);
      await closeDebugDrawer(tester);
    }

    await simulate('Maintenance');
    await settleOn(tester, find.text('Under maintenance'));
    expect(find.text('Under maintenance'), findsOneWidget);

    await tap(tester, find.text('Dev: reset demo'));
    await settleOn(tester, find.text('Under maintenance'), gone: true);
    expect(find.text('Under maintenance'), findsNothing);
    await openDebugAction(tester);
    expect(
      find.descendant(of: simulator, matching: find.text('Normal')),
      findsOneWidget,
    );
    await closeDebugDrawer(tester);

    await simulate('Update available');
    await settleOn(tester, find.text('Later'));
    expect(
      find.text(
        'A newer version is ready with the latest fixes and improvements.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Later'));
    expect(
      find.text(
        'A newer version is ready with the latest fixes and improvements.',
      ),
      findsNothing,
    );
  });

  testWidgets('an unreachable backend shows the offline banner', (
    tester,
  ) async {
    await launch(tester);
    const banner = "You're offline. Some things may not load.";
    final simulate = switchLabelled('Simulate unreachable backend');
    expect(find.text(banner), findsNothing);

    await openDebugAction(tester);
    await tap(tester, simulate);
    await closeDebugDrawer(tester);
    await settleOn(tester, find.text(banner));
    expect(find.text(banner), findsOneWidget);

    await openDebugAction(tester);
    await tap(tester, simulate);
    await closeDebugDrawer(tester);
    await settleOn(tester, find.text(banner), gone: true);
    expect(find.text(banner), findsNothing);
  });

  testWidgets(
    'remote config hides New item until the dev switch is turned off',
    (
      tester,
    ) async {
      await launch(tester);
      await settleOn(tester, find.text('New item'));
      expect(find.text('New item'), findsOneWidget);

      final hide = switchLabelled('Remote config hides New item');
      await openDebugAction(tester);
      await tap(tester, hide);
      await closeDebugDrawer(tester);
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Items'));
      await settleOn(tester, find.text('New item'), gone: true);
      expect(find.text('New item'), findsNothing);

      await openDebugAction(tester);
      await tap(tester, hide);
      await closeDebugDrawer(tester);
      await tap(tester, find.text('Settings'));
      await tap(tester, find.text('Items'));
      await settleOn(tester, find.text('New item'));
      expect(find.text('New item'), findsOneWidget);
    },
  );

  testWidgets('debug drawer: environment and a test notification tap', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.byKey(debugDrawerButtonKey));
    expect(find.text('DEV'), findsWidgets);
    expect(find.text('mock'), findsWidgets);
    await tap(tester, find.text('Actions'));
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(AppTextField, 'Deep link'),
        matching: find.byType(EditableText),
      ),
      '/items/1',
    );
    await tap(tester, find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Desk lamp'), findsWidgets);
    expect(find.text('Debug tools'), findsNothing);
  });
}
