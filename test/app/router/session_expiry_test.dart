import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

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
  testWidgets('an expiry on a public page lands on login with the notice', (
    tester,
  ) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    final router = await pumpRouter(
      tester,
      '/home?q=lamp',
      authEnabled: true,
      session: session,
    );

    await session.expireSession();
    await tester.pumpAndSettle();

    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/home?q=lamp')}',
    );
    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsOneWidget,
    );
  });

  testWidgets('a manual sign-out stays on a public page and shows no notice', (
    tester,
  ) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      session: session,
    );

    await session.signOut();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');

    router.go('/login');
    await tester.pumpAndSettle();
    expect(
      find.text('Your session expired. Sign in again to continue.'),
      findsNothing,
    );
  });
}
