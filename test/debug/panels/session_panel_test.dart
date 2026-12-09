import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_bedrock/debug/panels/session_panel.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump_debug_panel.dart';
import '../support/secrets.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

String _jwt(int expSeconds) {
  String part(Map<String, Object?> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part({'exp': expSeconds})}.c2lnbmF0dXJl';
}

void main() {
  late SessionManager session;
  final issued = DateTime.utc(2026, 12, 9, 8);
  final now = DateTime.utc(2026, 12, 9, 8, 1);

  setUp(() {
    final storage = _MockSecureStorage();
    when(() => storage.write(any(), any())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    session = SessionManager(storage);
  });

  Future<void> pump(
    WidgetTester tester, {
    MockBackend? backend,
    bool auth = true,
    ThemeMode themeMode = ThemeMode.light,
    double textScale = 1,
  }) => pumpDebugPanel(
    tester,
    SessionPanel(now: () => now),
    themeMode: themeMode,
    textScale: textScale,
    overrides: [
      authEnabledProvider.overrideWithValue(auth),
      sessionManagerProvider.overrideWithValue(session),
      mockBackendProvider.overrideWithValue(backend),
    ],
  );

  testWidgets('says so when authentication is off', (tester) async {
    await pump(tester, auth: false);
    expect(
      find.text('Authentication is off (ENABLE_AUTH=false).'),
      findsOneWidget,
    );
  });

  testWidgets('shows the user and demo token expiry times', (tester) async {
    final backend = MockBackend(clock: () => issued);
    final millis = issued.millisecondsSinceEpoch;
    await session.markAuthenticated(
      sessionToken: 'demo.a.$millis.1',
      refreshToken: 'demo.r.$millis.1',
      user: const CurrentUser(
        id: 'u-1',
        displayName: 'Demo User',
        email: 'demo@example.com',
      ),
    );
    await pump(tester, backend: backend);

    expect(find.text('authenticated'), findsOneWidget);
    expect(find.text('u-1'), findsOneWidget);
    expect(find.text('Demo User'), findsOneWidget);
    expect(find.text('demo@example.com'), findsOneWidget);
    final access = formatDebugTime(issued.add(backend.accessTokenLifetime));
    final refresh = formatDebugTime(issued.add(backend.refreshTokenLifetime));
    expect(find.textContaining(access), findsOneWidget);
    expect(find.textContaining(refresh), findsOneWidget);
    expect(find.text('Access token expires'), findsOneWidget);
    expect(find.text('Refresh token expires'), findsOneWidget);
  });

  testWidgets('opaque tokens read unknown', (tester) async {
    await session.markAuthenticated(
      sessionToken: 'opaque-access',
      refreshToken: 'opaque-refresh',
    );
    await pump(tester);
    expect(find.text('unknown (opaque token)'), findsNWidgets(2));
  });

  testWidgets('never renders opaque token values', (tester) async {
    final handle = tester.ensureSemantics();
    const access = 'access-SECRET-1234567890';
    const refresh = 'refresh-SECRET-0987654321';
    await session.markAuthenticated(
      sessionToken: access,
      refreshToken: refresh,
    );
    await pump(tester);
    expectNoTokenText(tester, [
      access,
      refresh,
    ], root: find.byType(SessionPanel));
    handle.dispose();
  });

  testWidgets('JWT shows its exp and never the token', (tester) async {
    final handle = tester.ensureSemantics();
    final exp = DateTime.utc(2026, 12, 9, 9);
    final jwt = _jwt(exp.millisecondsSinceEpoch ~/ 1000);
    await session.markAuthenticated(sessionToken: jwt);
    await pump(tester);
    expect(find.textContaining(formatDebugTime(exp)), findsOneWidget);
    expectNoTokenText(tester, [jwt], root: find.byType(SessionPanel));
    handle.dispose();
  });

  testWidgets('survives 2x text in dark', (tester) async {
    await session.markAuthenticated(sessionToken: 'opaque-access');
    await pump(tester, themeMode: ThemeMode.dark, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
