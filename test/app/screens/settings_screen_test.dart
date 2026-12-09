import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/app_gate_fakes.dart';
import '../../support/pump_app.dart';
import '../../support/pump_router.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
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

/// Reads the demo backend directly, as the mock source does over HTTP.
class _BackendSource implements RemoteConfigSource {
  _BackendSource(this.backend);

  final MockBackend backend;

  @override
  Future<Map<String, Object?>> fetch() async => Map.of(backend.remoteConfig);
}

Finder _switchLabelled(String label) => find.descendant(
  of: find.widgetWithText(AppSwitch, label),
  matching: find.byType(Switch),
);

void main() {
  const offline =
      "Signed in. Your account details will load when you're back online.";

  Future<SessionManager> pump(
    WidgetTester tester, {
    CurrentUser? user,
    MockBackend? backend,
    double textScale = 1,
    AppInfo? info,
    List<Override> extra = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', user: user);
    await pumpApp(
      tester,
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: const SettingsScreen(),
      ),
      surfaceSize: const Size(400, 1200),
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        sessionManagerProvider.overrideWithValue(session),
        authEnabledProvider.overrideWithValue(true),
        mockBackendProvider.overrideWithValue(backend),
        if (info != null) appInfoProvider.overrideWithValue(info),
        ...extra,
      ],
    );
    return session;
  }

  testWidgets('signed in with an unknown user: offline text and Sign out', (
    tester,
  ) async {
    await pump(tester, textScale: 2);
    expect(find.text(offline), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed in with a known user: no offline text', (tester) async {
    await pump(
      tester,
      user: const CurrentUser(id: '1', displayName: 'Ana'),
    );
    expect(find.text(offline), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('the dev action expires the backend access tokens', (
    tester,
  ) async {
    final backend = MockBackend(requireAuth: true);
    final login = await backend.handle(
      method: 'POST',
      path: '/auth/login',
      body: {'email': 'admin@example.com', 'password': 'demo1234'},
    );
    final token = (login.body! as Map<String, dynamic>)['token'];
    await pump(tester, backend: backend);

    await tester.tap(find.text('Dev: expire access token'));
    await tester.pump();

    final me = await backend.handle(
      method: 'GET',
      path: '/auth/me',
      headers: {'Authorization': 'Bearer $token'},
    );
    expect(me.statusCode, 401);
    expect(find.text('Dev: expire whole session'), findsOneWidget);
  });

  testWidgets('no dev actions without the mock backend', (tester) async {
    await pump(tester);
    expect(find.text('Dev: expire access token'), findsNothing);
  });

  testWidgets('shows the installed version and build', (tester) async {
    await pump(
      tester,
      info: const AppInfo(version: '1.2.3', buildNumber: '45'),
    );
    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('an unknown version says so', (tester) async {
    await pump(tester);
    expect(find.text('Version unavailable'), findsOneWidget);
  });

  testWidgets('the gate simulator needs the mock backend and gates on', (
    tester,
  ) async {
    await pump(tester, backend: MockBackend());
    expect(find.text('Dev: simulate app gate'), findsNothing);
  });

  testWidgets('choosing a scenario sets it and re-checks', (tester) async {
    final backend = MockBackend();
    final repo = FakePolicyRepository(Success(policy()));
    await pump(
      tester,
      backend: backend,
      extra: gateOverrides(repository: repo),
    );
    expect(find.text('Dev: simulate app gate'), findsWidgets);
    // In the app, AppGate has already created the controller (one check);
    // Settings alone would only start the retry, which the first check joins.
    ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    ).read(appGateProvider);
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppDropdownField<GateScenario>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance').last);
    await tester.pumpAndSettle();
    expect(backend.gateScenario, GateScenario.maintenance);
    expect(repo.calls, greaterThanOrEqualTo(2));
  });

  testWidgets('the simulator follows a reset made elsewhere', (tester) async {
    final backend = MockBackend();
    final repo = FakePolicyRepository(Success(policy()));
    await pump(
      tester,
      backend: backend,
      extra: gateOverrides(repository: repo),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    container.read(appGateProvider);
    await tester.pumpAndSettle();

    repo.result = Success(policy(maintenance: true));
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppDropdownField<GateScenario>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance').last);
    await tester.pumpAndSettle();
    expect(find.text('Maintenance'), findsOneWidget);

    // What the maintenance screen's "Dev: reset demo" does.
    backend.gateScenario = GateScenario.normal;
    repo.result = Success(policy());
    await container.read(appGateProvider.notifier).retry();
    await tester.pumpAndSettle();
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('Maintenance'), findsNothing);
  });

  testWidgets('the dev switch makes the mock backend unreachable', (
    tester,
  ) async {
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
    expect(find.text('Dev: simulate unreachable backend'), findsOneWidget);
    // Tap the Switch itself: the centre of the whole AppSwitch row is its label.
    final toggle = find.descendant(
      of: find.byType(AppSwitch),
      matching: find.byType(Switch),
    );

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
    await pump(tester, backend: MockBackend());
    expect(find.text('Dev: simulate unreachable backend'), findsNothing);
  });

  testWidgets('Share usage data shows only with analytics on', (tester) async {
    await pump(tester);
    expect(find.text('Share usage data'), findsNothing);
  });

  testWidgets('Share usage data turns consent off and on', (tester) async {
    final analytics = RecordingAnalyticsService();
    await pump(
      tester,
      extra: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(find.text('Share usage data'), findsOneWidget);
    expect(
      find.text(
        'Usage statistics (never your name or email) help improve the app.',
      ),
      findsOneWidget,
    );
    final toggle = _switchLabelled('Share usage data');
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(analytics.consented, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
  });

  testWidgets('Rate this app opens the store link, never the prompt', (
    tester,
  ) async {
    final review = RecordingReviewPrompter();
    final launched = <Uri>[];
    final url = Uri.parse('https://play.google.com/store/apps/details?id=x');
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(review),
        appStoreUrlProvider.overrideWithValue(url),
        storeLauncherProvider.overrideWithValue(
          (uri) async => launched.add(uri),
        ),
      ],
    );
    await tester.ensureVisible(find.text('Rate this app'));
    await tester.tap(find.text('Rate this app'));
    await tester.pump();
    expect(launched, [url]);
    expect(review.calls, isEmpty);
  });

  testWidgets('Rate this app needs review on and a store link', (
    tester,
  ) async {
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('Rate this app is hidden with review off', (tester) async {
    await pump(
      tester,
      extra: [
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('the remote-config dev switch edits the demo and refreshes', (
    tester,
  ) async {
    final backend = MockBackend();
    final config = _RecordingRemoteConfig();
    await pump(
      tester,
      backend: backend,
      extra: [remoteConfigProvider.overrideWithValue(config)],
    );
    const label = 'Dev: remote config hides New item';
    final toggle = _switchLabelled(label);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isFalse);
    expect(config.calls, ['refresh force=true']);

    await tester.tap(toggle);
    await tester.pump();
    expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isTrue);
  });

  testWidgets('no remote-config dev switch without remote config', (
    tester,
  ) async {
    await pump(tester, backend: MockBackend());
    expect(find.text('Dev: remote config hides New item'), findsNothing);
  });

  testWidgets('the dev switch hides New item without a restart', (
    tester,
  ) async {
    final backend = MockBackend();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: _BackendSource(backend),
    );
    addTearDown(config.dispose);
    final router = await pumpRouter(
      tester,
      Routes.settings,
      overrides: [
        mockBackendProvider.overrideWithValue(backend),
        remoteConfigProvider.overrideWithValue(config),
      ],
    );
    final toggle = _switchLabelled('Dev: remote config hides New item');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    router.go(Routes.home);
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsNothing);
  });

  testWidgets('the new rows fit at 2x text', (tester) async {
    await pump(
      tester,
      textScale: 2,
      backend: MockBackend(),
      extra: [
        analyticsProvider.overrideWithValue(RecordingAnalyticsService()),
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
        remoteConfigProvider.overrideWithValue(_RecordingRemoteConfig()),
      ],
    );
    expect(tester.takeException(), isNull);
  });
}
