import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/panels/actions_panel.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_gate_fakes.dart';
import '../../support/review_fakes.dart';
import '../support/pump_debug_panel.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<void> clear() async => values.clear();
}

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

Finder _switchLabelled(String label) => find.descendant(
  of: find.widgetWithText(AppSwitch, label),
  matching: find.byType(Switch),
);

Env _env({Map<String, String> extra = const {}}) => Env.fromMap(Flavor.dev, {
  'API_MODE': 'mock',
  'ENABLE_AUTH': 'false',
  ...extra,
});

void main() {
  late KeyValueStore store;
  late _MemoryStorage storage;
  late SessionManager session;
  late AppLogger logger;

  setUp(() => logger = AppLogger());

  Future<void> setUpStore([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    store = await KeyValueStore.create();
    storage = _MemoryStorage();
    session = SessionManager(storage);
  }

  List<Override> base({
    MockBackend? backend,
    Env? env,
    Map<String, String> file = const {},
    bool auth = false,
    List<Override> extra = const [],
  }) => [
    keyValueStoreProvider.overrideWithValue(store),
    sessionManagerProvider.overrideWithValue(session),
    secureStorageProvider.overrideWithValue(storage),
    authEnabledProvider.overrideWithValue(auth),
    mockBackendProvider.overrideWithValue(backend),
    envProvider.overrideWithValue(env ?? _env()),
    envFileValuesProvider.overrideWithValue(file),
    ...extra,
  ];

  Future<void> pump(
    WidgetTester tester, {
    MockBackend? backend,
    Env? env,
    Map<String, String> file = const {},
    bool auth = false,
    VoidCallback? onClose,
    VoidCallback? onHideButton,
    double textScale = 1,
    List<Override> extra = const [],
  }) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpDebugPanel(
      tester,
      ActionsPanel(onClose: onClose, onHideButton: onHideButton),
      textScale: textScale,
      overrides: base(
        backend: backend,
        env: env,
        file: file,
        auth: auth,
        extra: extra,
      ),
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  group('mock backend controls', () {
    testWidgets('Expire access token makes the next authed request 401', (
      tester,
    ) async {
      await setUpStore();
      final backend = MockBackend(requireAuth: true);
      final login = await backend.handle(
        method: 'POST',
        path: '/auth/login',
        body: {'email': 'admin@example.com', 'password': 'demo1234'},
      );
      final token = (login.body! as Map<String, dynamic>)['token'];
      await session.markAuthenticated(sessionToken: 'a');
      await pump(tester, backend: backend, auth: true);

      await tapText(tester, 'Expire access token');

      final me = await backend.handle(
        method: 'GET',
        path: '/auth/me',
        headers: {'Authorization': 'Bearer $token'},
      );
      expect(me.statusCode, 401);
      expect(find.text('Expire whole session'), findsOneWidget);
    });

    testWidgets('no expire buttons when signed out or without a backend', (
      tester,
    ) async {
      await setUpStore();
      await pump(tester, backend: MockBackend(), auth: true);
      expect(find.text('Expire access token'), findsNothing);

      await session.markAuthenticated(sessionToken: 'a');
      await pump(tester, auth: true);
      expect(find.text('Expire access token'), findsNothing);
      expect(find.text('Reset demo'), findsNothing);
    });

    testWidgets('the gate simulator needs gates on', (tester) async {
      await setUpStore();
      await pump(tester, backend: MockBackend());
      expect(find.text('Simulate app gate'), findsNothing);
    });

    testWidgets('choosing a scenario sets it and re-checks', (tester) async {
      await setUpStore();
      final backend = MockBackend();
      final repo = FakePolicyRepository(Success(policy()));
      await pump(
        tester,
        backend: backend,
        extra: gateOverrides(repository: repo),
      );
      expect(find.text('Simulate app gate'), findsWidgets);
      ProviderScope.containerOf(
        tester.element(find.byType(ActionsPanel)),
      ).read(appGateProvider);
      await tester.pumpAndSettle();
      expect(repo.calls, 1);

      final dropdown = find.byWidgetPredicate(
        (w) => w is AppDropdownField<GateScenario>,
      );
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maintenance').last);
      await tester.pumpAndSettle();
      expect(backend.gateScenario, GateScenario.maintenance);
      expect(repo.calls, greaterThanOrEqualTo(2));
    });

    testWidgets('the simulator follows a change made elsewhere', (
      tester,
    ) async {
      await setUpStore();
      final backend = MockBackend();
      final repo = FakePolicyRepository(Success(policy()));
      await pump(
        tester,
        backend: backend,
        extra: gateOverrides(repository: repo),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ActionsPanel)),
      );
      container.read(appGateProvider);
      await tester.pumpAndSettle();
      repo.result = Success(policy(maintenance: true));
      backend.gateScenario = GateScenario.maintenance;
      await container.read(appGateProvider.notifier).retry();
      await tester.pumpAndSettle();
      expect(find.text('Maintenance'), findsOneWidget);

      backend.gateScenario = GateScenario.normal;
      repo.result = Success(policy());
      await container.read(appGateProvider.notifier).retry();
      await tester.pumpAndSettle();
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Maintenance'), findsNothing);
    });

    testWidgets('the unreachable switch flips the adapter and probes', (
      tester,
    ) async {
      await setUpStore();
      final adapter = MockDioAdapter(MockBackend());
      var probes = 0;
      final reachability = ReachabilityConnectivityService(
        interface: const AssumeOnlineConnectivityService(),
        probe: () async {
          probes++;
          return true;
        },
      );
      addTearDown(reachability.dispose);
      await pump(
        tester,
        backend: MockBackend(),
        extra: [
          mockDioAdapterProvider.overrideWithValue(adapter),
          reachabilityProvider.overrideWithValue(reachability),
        ],
      );
      final toggle = _switchLabelled('Simulate unreachable backend');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(adapter.scenario, MockScenario.offline);
      expect(probes, 1);

      await tester.tap(toggle);
      await tester.pump();
      expect(adapter.scenario, MockScenario.normal);
    });

    testWidgets('no unreachable switch without the mock adapter', (
      tester,
    ) async {
      await setUpStore();
      await pump(tester, backend: MockBackend());
      expect(find.text('Simulate unreachable backend'), findsNothing);
    });

    testWidgets('the remote-config switch edits the demo and refreshes', (
      tester,
    ) async {
      await setUpStore();
      final backend = MockBackend();
      final config = _RecordingRemoteConfig();
      await pump(
        tester,
        backend: backend,
        extra: [remoteConfigProvider.overrideWithValue(config)],
      );
      final toggle = _switchLabelled('Remote config hides New item');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isFalse);
      expect(config.calls, ['refresh force=true']);

      await tester.tap(toggle);
      await tester.pump();
      expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isTrue);
    });

    testWidgets('no remote-config switch without remote config', (
      tester,
    ) async {
      await setUpStore();
      await pump(tester, backend: MockBackend());
      expect(find.text('Remote config hides New item'), findsNothing);
    });

    testWidgets('Reset demo puts the simulations back to normal', (
      tester,
    ) async {
      await setUpStore();
      final backend = MockBackend()..gateScenario = GateScenario.maintenance;
      final adapter = MockDioAdapter(backend)..scenario = MockScenario.offline;
      backend.remoteConfig[ItemsConfig.createEnabled.name] = false;
      final config = _RecordingRemoteConfig();
      await pump(
        tester,
        backend: backend,
        extra: [
          mockDioAdapterProvider.overrideWithValue(adapter),
          remoteConfigProvider.overrideWithValue(config),
        ],
      );
      await tapText(tester, 'Reset demo');
      expect(backend.gateScenario, GateScenario.normal);
      expect(adapter.scenario, MockScenario.normal);
      expect(
        backend.remoteConfig[ItemsConfig.createEnabled.name],
        isNot(false),
      );
      expect(config.calls, contains('refresh force=true'));
    });
  });

  group('deep link', () {
    Future<void> pumpWithRouter(
      WidgetTester tester, {
      VoidCallback? onClose,
    }) async {
      await setUpStore();
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(body: ActionsPanel(onClose: onClose)),
          ),
          GoRoute(
            path: '/items/:id',
            builder: (_, state) =>
                Scaffold(body: Text('item ${state.pathParameters['id']}')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...base(),
            goRouterProvider.overrideWithValue(router),
            loggerProvider.overrideWithValue(logger),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.forBrightness(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> enter(WidgetTester tester, String link) async {
      await tester.enterText(find.byType(TextField).first, link);
      await tapText(tester, 'Open');
    }

    testWidgets('opens an app link and closes the drawer', (tester) async {
      var closed = 0;
      await pumpWithRouter(tester, onClose: () => closed++);
      expect(find.text('Deep link'), findsOneWidget);
      await enter(tester, '/items/1');
      expect(find.text('item 1'), findsOneWidget);
      expect(closed, 1);
    });

    testWidgets('refuses a foreign link', (tester) async {
      var closed = 0;
      await pumpWithRouter(tester, onClose: () => closed++);
      await enter(tester, 'https://evil.example/x');
      expect(find.text('Refused: not an app link'), findsOneWidget);
      expect(find.textContaining('item '), findsNothing);
      expect(closed, 0);
      final log = logger.talker.history
          .map((e) => e.generateTextMessage())
          .join('\n');
      expect(log, contains('Deep link refused: https://evil.example/x'));
    });

    testWidgets('a refused link is logged sanitized and length-limited', (
      tester,
    ) async {
      await pumpWithRouter(tester);
      await enter(tester, 'x${'a' * 300}');
      final log = logger.talker.history
          .map((e) => e.generateTextMessage())
          .join('\n');
      expect(log, contains('Deep link refused: x${'a' * 199}…'));
      expect(log, isNot(contains('a' * 201)));
    });
  });

  group('API mode', () {
    Future<void> choose(WidgetTester tester, String mode) async {
      await tester.ensureVisible(find.text(mode));
      await tester.tap(find.text(mode));
      await tester.pumpAndSettle();
    }

    final validFile = {
      'ENABLE_AUTH': 'false',
      'REMOTE_API_BASE_URL': 'https://api.example.com',
    };

    testWidgets('remote without REMOTE_API_BASE_URL is refused', (
      tester,
    ) async {
      await setUpStore();
      await pump(tester);
      expect(
        find.text('Remote needs REMOTE_API_BASE_URL in .env.dev.'),
        findsOneWidget,
      );
      await choose(tester, 'Remote');
      expect(find.text('Set REMOTE_API_BASE_URL in .env.dev.'), findsOneWidget);
      expect(store.getString(DebugPrefKeys.apiMode), isNull);
    });

    testWidgets('remote with auth enabled shows the AuthRepository refusal', (
      tester,
    ) async {
      await setUpStore();
      await pump(
        tester,
        file: {
          'ENABLE_AUTH': 'true',
          'REMOTE_API_BASE_URL': 'https://api.example.com',
        },
      );
      await choose(tester, 'Remote');
      expect(find.textContaining('AuthRepository'), findsOneWidget);
      expect(store.getString(DebugPrefKeys.apiMode), isNull);
    });

    testWidgets('a valid switch is confirmed and stored', (tester) async {
      await setUpStore();
      await pump(tester, file: validFile);
      await choose(tester, 'Remote');
      expect(
        find.textContaining('signs you out and clears cached data'),
        findsOneWidget,
      );
      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(store.getString(DebugPrefKeys.apiMode), 'remote');
      expect(
        find.text('Close and reopen the app to use remote.'),
        findsOneWidget,
      );
    });

    testWidgets('cancelling stores nothing', (tester) async {
      await setUpStore();
      await pump(tester, file: validFile);
      await choose(tester, 'Remote');
      // The corner close dismisses the dialog without confirming.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(store.getString(DebugPrefKeys.apiMode), isNull);
      expect(find.textContaining('Close and reopen'), findsNothing);
    });

    testWidgets('switching back to the file mode clears the override', (
      tester,
    ) async {
      await setUpStore({DebugPrefKeys.apiMode: 'remote'});
      await pump(
        tester,
        file: {...validFile, 'API_MODE': 'mock'},
        env: _env(
          extra: {
            'API_MODE': 'remote',
            'API_BASE_URL': 'https://api.example.com',
          },
        ),
      );
      await choose(tester, 'Mock');
      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(store.getString(DebugPrefKeys.apiMode), isNull);
      expect(
        find.text('Close and reopen the app to use mock.'),
        findsOneWidget,
      );
      // The selector shows the mode the next launch uses.
      final selected = tester
          .widget<SegmentedButton<ApiMode>>(
            find.byType(SegmentedButton<ApiMode>),
          )
          .selected;
      expect(selected, {ApiMode.mock});
      // Choosing it again is a no-op: no dialog, no second wipe, no message.
      storage.values['token'] = 'kept';
      await choose(tester, 'Mock');
      expect(find.text('Switch'), findsNothing);
      expect(storage.values['token'], 'kept');
      // Choosing the running mode (remote) is a switch.
      await choose(tester, 'Remote');
      expect(find.text('Switch'), findsOneWidget);
    });

    testWidgets('choosing the mode the next launch uses does nothing', (
      tester,
    ) async {
      await setUpStore();
      await pump(tester, file: validFile);
      await choose(tester, 'Mock');
      expect(find.text('Switch'), findsNothing);
      expect(store.getString(DebugPrefKeys.apiMode), isNull);
    });
  });

  group('data and drawer', () {
    testWidgets('Reset review state removes the review keys', (tester) async {
      await setUpStore({
        PrefKeys.reviewFirstSeen: '2026-01-01T00:00:00Z',
        PrefKeys.reviewSignificantEvents: 2,
        PrefKeys.reviewLastRequested: '2026-02-01T00:00:00Z',
        PrefKeys.themeColor: 'x',
      });
      await pump(
        tester,
        extra: [
          reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
        ],
      );
      await tapText(tester, 'Reset review state');
      expect(store.getString(PrefKeys.reviewFirstSeen), isNull);
      expect(store.getInt(PrefKeys.reviewSignificantEvents), isNull);
      expect(store.getString(PrefKeys.reviewLastRequested), isNull);
      expect(store.getString(PrefKeys.themeColor), 'x');
    });

    testWidgets('no Reset review state with review off', (tester) async {
      await setUpStore();
      await pump(tester);
      expect(find.text('Reset review state'), findsNothing);
    });

    testWidgets('Clear app data: cancel changes nothing, confirm clears', (
      tester,
    ) async {
      await setUpStore({PrefKeys.themeColor: 'x'});
      await pump(tester);
      await tapText(tester, 'Clear app data');
      expect(find.text('Clear app data?'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(store.getString(PrefKeys.themeColor), 'x');
      expect(find.text('Close and reopen the app.'), findsNothing);

      await tapText(tester, 'Clear app data');
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(store.getString(PrefKeys.themeColor), isNull);
      expect(find.text('Close and reopen the app.'), findsOneWidget);
    });

    testWidgets('Hide bug button calls back', (tester) async {
      await setUpStore();
      var hidden = 0;
      await pump(tester, onHideButton: () => hidden++);
      await tapText(tester, 'Hide bug button until restart');
      expect(hidden, 1);
    });

    testWidgets('fits at 2x text with everything on', (tester) async {
      await setUpStore();
      await pump(
        tester,
        textScale: 2,
        backend: MockBackend(),
        auth: true,
        extra: [
          reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
          remoteConfigProvider.overrideWithValue(_RecordingRemoteConfig()),
        ],
      );
      expect(tester.takeException(), isNull);
    });
  });
}
