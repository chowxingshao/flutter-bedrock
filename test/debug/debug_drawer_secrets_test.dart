import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/debug/debug_drawer.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/debug_drawer_overrides.dart';
import 'support/pump_debug_drawer_host.dart';
import 'support/secrets.dart';

const _tabs = ['Environment', 'Logs', 'Session', 'Services', 'Actions'];

String _jwt(int expSeconds) {
  String part(Map<String, Object?> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'u-1', 'exp': expSeconds})}.'
      'c2lnbmF0dXJlLW9mLWEtcmVhbC1zaGFwZWQtand0';
}

void main() {
  /// Signs in with [access]/[refresh], opens the drawer and checks every tab.
  Future<void> expectNoTokenInAnyTab(
    WidgetTester tester, {
    required String access,
    required String refresh,
    void Function()? onSessionTab,
  }) async {
    // Tall enough that every panel builds all of its rows (a ListView
    // builds only what is near the screen).
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemorySecureStorage();
    final session = SessionManager(storage);
    await session.markAuthenticated(
      sessionToken: access,
      refreshToken: refresh,
      user: const CurrentUser(
        id: 'u-1',
        displayName: 'Demo User',
        email: 'demo@example.com',
      ),
    );
    await pumpDebugDrawerHost(
      tester,
      overrides: (store) => debugDrawerTestOverrides(
        store: store,
        session: session,
        secureStorage: storage,
        auth: true,
        backend: MockBackend(),
      ),
    );
    await tester.tap(find.byKey(debugDrawerButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(DebugDrawer), findsOneWidget);

    for (final tab in _tabs) {
      await tapDrawerTab(tester, tab);
      if (tab == 'Session') {
        expect(find.text('Demo User'), findsOneWidget);
        onSessionTab?.call();
      }
      expectNoTokenText(tester, [access, refresh]);
    }
  }

  testWidgets('opaque tokens appear in no tab', (tester) async {
    final handle = tester.ensureSemantics();
    await expectNoTokenInAnyTab(
      tester,
      access: 'access-SECRET-1234567890',
      refresh: 'refresh-SECRET-0987654321',
      onSessionTab: () => expect(
        find.text('unknown (opaque token)'),
        findsNWidgets(2),
      ),
    );
    handle.dispose();
  });

  testWidgets('a real-shaped JWT shows its expiry, never its text', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final exp = DateTime.now().toUtc().add(const Duration(hours: 1));
    final expSeconds = exp.millisecondsSinceEpoch ~/ 1000;
    final at = DateTime.fromMillisecondsSinceEpoch(
      expSeconds * 1000,
      isUtc: true,
    );
    await expectNoTokenInAnyTab(
      tester,
      access: _jwt(expSeconds),
      refresh: _jwt(expSeconds + 3600),
      onSessionTab: () => expect(
        find.textContaining(formatDebugTime(at)),
        findsOneWidget,
      ),
    );
    handle.dispose();
  });
}
