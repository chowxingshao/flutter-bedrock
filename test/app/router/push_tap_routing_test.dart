import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

class _FakeTapSource implements PushTapSource {
  final _taps = PendingTapStream();
  int initCalls = 0;
  bool failInit = false;

  void tap(String? deepLink) =>
      _taps.add(PushTap({'type': 'x', 'deepLink': ?deepLink}));

  @override
  Future<void> init() async {
    initCalls++;
    if (failInit) throw StateError('no push');
  }

  @override
  PushTap? takePendingTap() => _taps.takePending();
  @override
  Stream<PushTap> get onNotificationTap => _taps.stream;
}

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  late _FakeTapSource source;
  late AppLogger logger;

  setUp(() {
    source = _FakeTapSource();
    logger = AppLogger();
  });

  List<Override> overrides() => [
    pushTapSourceProvider.overrideWithValue(source),
    loggerProvider.overrideWithValue(logger),
  ];

  testWidgets('push starts once after the first frame', (tester) async {
    await pumpRouter(tester, '/home', overrides: overrides());
    expect(source.initCalls, 1);
  });

  testWidgets('an init failure is logged and the app keeps routing', (
    tester,
  ) async {
    source.failInit = true;
    final router = await pumpRouter(tester, '/home', overrides: overrides());
    final log = logger.talker.history
        .map((e) => e.generateTextMessage())
        .join('\n');
    expect(log, contains('Push notifications failed to start'));
    source.tap('/items/2');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/2');
  });

  testWidgets('a warm tap pushes over the current page; Back returns', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/settings',
      overrides: overrides(),
    );
    source.tap('/items/2');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/2');
    expect(find.text('Notebook'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/settings');
  });

  testWidgets('a tap to a tab switches to it', (tester) async {
    final router = await pumpRouter(
      tester,
      '/items/1',
      overrides: overrides(),
    );
    source.tap('/settings');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/settings');
    expect(router.canPop(), isFalse);
  });

  testWidgets('a cold-start tap opens over Home', (tester) async {
    source.tap('/items/1');
    final router = await pumpRouter(
      tester,
      null,
      overrides: overrides(),
    );
    expect(currentLocation(router), '/items/1');
    expect(find.text('Desk lamp'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });

  testWidgets('signed out: sign in first, then the tapped page', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      session: SessionManager(_MemoryStorage()),
      overrides: overrides(),
    );
    source.tap('/items/new');
    await tester.pumpAndSettle();
    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/items/new')}',
    );

    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/new');
  });

  testWidgets('without the permission, the forbidden page', (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(
      sessionToken: 'a',
      refreshToken: 'r',
      user: const CurrentUser(
        id: 'v',
        displayName: 'Viewer',
        roles: {'items.read'},
      ),
    );
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      session: session,
      overrides: overrides(),
    );
    source.tap('/items/new');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/forbidden');
  });

  testWidgets('a link the app cannot open is ignored and logged', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/home',
      overrides: overrides(),
    );
    for (final link in [
      'https://evil.example/items/1',
      '/nowhere',
      null,
    ]) {
      source.tap(link);
      await tester.pumpAndSettle();
      expect(currentLocation(router), '/home', reason: '$link');
    }
    final log = logger.talker.history
        .map((e) => e.generateTextMessage())
        .join('\n');
    expect(log, contains('Push tap ignored: https://evil.example/items/1'));
    expect(log, contains('Push tap ignored: /nowhere'));
    expect(log, contains('Push tap ignored: (no deepLink)'));
  });

  testWidgets('an ignored link is logged short and on one line', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/home',
      overrides: overrides(),
    );
    final hostile = '/nowhere\nFORGED ERROR\r\u2028${'x' * 500}';
    source.tap(hostile);
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
    final message = logger.talker.history
        .map((e) => e.message ?? '')
        .singleWhere((m) => m.startsWith('Push tap ignored: '));
    final logged = message.substring('Push tap ignored: '.length);
    expect(logged, startsWith('/nowhere?FORGED ERROR??xxx'));
    expect(logged, hasLength(201));
    expect(logged, endsWith('x\u2026'));
    expect(message, isNot(contains('\n')));
    expect(message, isNot(contains('\r')));
  });

  test('push off: no tap source', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(pushTapSourceProvider), isNull);
  });
}
