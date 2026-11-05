import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

void main() {
  late _MockSecureStorage storage;
  late SessionManager session;

  setUp(() {
    storage = _MockSecureStorage();
    session = SessionManager(storage);
    when(() => storage.write(any(), any())).thenAnswer((_) async {});
    when(() => storage.delete(any())).thenAnswer((_) async {});
    when(() => storage.clear()).thenAnswer((_) async {});
  });

  test('starts in the unknown status', () {
    expect(session.status, AuthStatus.unknown);
    expect(session.isAuthenticated, isFalse);
  });

  test('restore() becomes authenticated when a session token exists', () async {
    when(
      () => storage.read(SecureStorageKeys.sessionToken),
    ).thenAnswer((_) async => 'token');

    await session.restore();

    expect(session.status, AuthStatus.authenticated);
    expect(session.sessionToken, 'token');
  });

  test('restore() becomes unauthenticated when no token exists', () async {
    when(() => storage.read(any())).thenAnswer((_) async => null);

    await session.restore();

    expect(session.status, AuthStatus.unauthenticated);
  });

  test(
    'markAuthenticated() persists the token, sets the user, and notifies',
    () async {
      var notified = 0;
      session.addListener(() => notified++);

      const user = CurrentUser(id: 'u1', displayName: 'Test User');
      await session.markAuthenticated(sessionToken: 'a', user: user);

      expect(session.isAuthenticated, isTrue);
      expect(session.currentUser, user);
      expect(notified, 1);
      verify(
        () => storage.write(SecureStorageKeys.sessionToken, 'a'),
      ).called(1);
    },
  );

  test('signOut() removes the token and returns to unauthenticated', () async {
    await session.markAuthenticated(sessionToken: 'a');
    await session.signOut();

    expect(session.status, AuthStatus.unauthenticated);
    expect(session.sessionToken, isNull);
    expect(session.currentUser, isNull);
    verify(() => storage.delete(SecureStorageKeys.sessionToken)).called(1);
  });
}
