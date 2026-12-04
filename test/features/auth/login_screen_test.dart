import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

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
  const notice = 'Your session expired. Sign in again to continue.';

  testWidgets(
    'shows the notice once after an expiry, and it can be dismissed',
    (
      tester,
    ) async {
      final session = SessionManager(_MemoryStorage());
      await session.markAuthenticated(sessionToken: 'a');
      await session.expireSession();

      await pumpApp(
        tester,
        const LoginScreen(),
        overrides: [sessionManagerProvider.overrideWithValue(session)],
      );

      expect(find.text(notice), findsOneWidget);
      expect(session.lastSignOutReason, isNull);
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text(notice), findsNothing);
    },
  );

  testWidgets('no notice after a manual sign-out', (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a');
    await session.signOut();

    await pumpApp(
      tester,
      const LoginScreen(),
      overrides: [sessionManagerProvider.overrideWithValue(session)],
    );

    expect(find.text(notice), findsNothing);
  });
}
