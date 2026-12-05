import 'dart:async';

import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/auth_status_provider.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    when(
      () => storage.read(SecureStorageKeys.refreshToken),
    ).thenAnswer((_) async => null);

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

  group('refresh token', () {
    test('restore() loads the refresh token', () async {
      when(
        () => storage.read(SecureStorageKeys.sessionToken),
      ).thenAnswer((_) async => 'access');
      when(
        () => storage.read(SecureStorageKeys.refreshToken),
      ).thenAnswer((_) async => 'refresh');

      await session.restore();

      expect(session.refreshToken, 'refresh');
    });

    test(
      'markAuthenticated stores both tokens and clears the reason',
      () async {
        await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
        await session.expireSession();
        await session.markAuthenticated(sessionToken: 'a2', refreshToken: 'r2');

        expect(session.refreshToken, 'r2');
        expect(session.lastSignOutReason, isNull);
        verify(
          () => storage.write(SecureStorageKeys.refreshToken, 'r2'),
        ).called(1);
      },
    );

    test('updateTokens replaces tokens without notifying', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      await session.updateTokens(
        generation: session.generation,
        sessionToken: 'a2',
        refreshToken: 'r2',
      );

      expect(session.sessionToken, 'a2');
      expect(session.refreshToken, 'r2');
      expect(session.status, AuthStatus.authenticated);
      expect(notified, 0);
    });

    test('updateTokens does nothing once signed out', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      await session.signOut();
      clearInteractions(storage);

      await session.updateTokens(
        generation: session.generation,
        sessionToken: 'a2',
        refreshToken: 'r2',
      );

      expect(session.sessionToken, isNull);
      verifyNever(() => storage.write(any(), any()));
    });

    test('a sign-out during updateTokens leaves no token in storage', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      final gate = Completer<void>();
      when(
        () => storage.write(SecureStorageKeys.sessionToken, 'a2'),
      ).thenAnswer((_) => gate.future);

      final update = session.updateTokens(
        generation: session.generation,
        sessionToken: 'a2',
        refreshToken: 'r2',
      );
      await session.signOut();
      gate.complete();
      await update;

      expect(session.sessionToken, isNull);
      verify(() => storage.delete(SecureStorageKeys.sessionToken)).called(2);
    });
  });

  group('generation', () {
    test('changes on sign-in and when the session ends', () async {
      final initial = session.generation;
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      final signedIn = session.generation;
      expect(signedIn, isNot(initial));

      await session.expireSession();
      final expired = session.generation;
      expect(expired, isNot(signedIn));

      await session.markAuthenticated(sessionToken: 'b', refreshToken: 'rb');
      final again = session.generation;
      expect(again, isNot(expired));

      await session.signOut();
      expect(session.generation, isNot(again));
    });

    test('updateTokens from an earlier session is a no-op', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      final first = session.generation;
      await session.signOut();
      await session.markAuthenticated(sessionToken: 'b', refreshToken: 'rb');
      clearInteractions(storage);

      await session.updateTokens(
        generation: first,
        sessionToken: 'a2',
        refreshToken: 'r2',
      );

      expect(session.sessionToken, 'b');
      expect(session.refreshToken, 'rb');
      verifyNever(() => storage.write(any(), any()));
    });

    test(
      'a sign-in during updateTokens leaves the new tokens stored',
      () async {
        final stored = <String, String>{};
        when(() => storage.write(any(), any())).thenAnswer((call) async {
          stored[call.positionalArguments[0] as String] =
              call.positionalArguments[1] as String;
        });
        await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
        final gate = Completer<void>();
        when(
          () => storage.write(SecureStorageKeys.sessionToken, 'a2'),
        ).thenAnswer((_) async {
          await gate.future;
          stored[SecureStorageKeys.sessionToken] = 'a2';
        });

        final update = session.updateTokens(
          generation: session.generation,
          sessionToken: 'a2',
          refreshToken: 'r2',
        );
        await session.signOut();
        await session.markAuthenticated(sessionToken: 'b', refreshToken: 'rb');
        gate.complete();
        await update;

        expect(session.sessionToken, 'b');
        expect(session.refreshToken, 'rb');
        expect(stored[SecureStorageKeys.sessionToken], 'b');
        expect(stored[SecureStorageKeys.refreshToken], 'rb');
      },
    );
  });

  group('ending a session', () {
    test('expireSession clears both tokens and records expired', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');

      await session.expireSession();

      expect(session.status, AuthStatus.unauthenticated);
      expect(session.sessionToken, isNull);
      expect(session.refreshToken, isNull);
      expect(session.lastSignOutReason, SignOutReason.expired);
      verify(() => storage.delete(SecureStorageKeys.refreshToken)).called(1);
    });

    test('expireSession twice notifies once', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      await Future.wait([session.expireSession(), session.expireSession()]);

      expect(notified, 1);
    });

    test('signOut records user, not expired', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');

      await session.signOut();

      expect(session.lastSignOutReason, SignOutReason.user);
      expect(session.refreshToken, isNull);
    });

    test('a failing storage delete still notifies listeners', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      when(() => storage.delete(any())).thenThrow(StateError('disk full'));
      var notified = 0;
      session.addListener(() => notified++);

      await expectLater(session.expireSession(), throwsStateError);

      expect(session.isAuthenticated, isFalse);
      expect(notified, 1);
    });

    test('acknowledgeSignOutReason clears the reason', () async {
      await session.markAuthenticated(sessionToken: 'a');
      await session.expireSession();

      session.acknowledgeSignOutReason();

      expect(session.lastSignOutReason, isNull);
    });
  });

  group('setCurrentUser', () {
    const user = CurrentUser(id: '1', displayName: 'Ana');

    test('fills the user and notifies, tokens unchanged', () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      var notified = 0;
      session.addListener(() => notified++);

      session.setCurrentUser(user);

      expect(session.currentUser, user);
      expect(session.sessionToken, 'a');
      expect(notified, 1);
    });

    test('does nothing when signed out', () {
      session.setCurrentUser(user);
      expect(session.currentUser, isNull);
    });
  });

  test('reload() also re-reads the refresh token', () async {
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    when(
      () => storage.read(SecureStorageKeys.sessionToken),
    ).thenAnswer((_) async => 'a');
    when(
      () => storage.read(SecureStorageKeys.refreshToken),
    ).thenAnswer((_) async => 'r-new');

    await session.reload();

    expect(session.refreshToken, 'r-new');
  });

  test('a refresh landing during reload() is not undone', () async {
    await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
    final read = Completer<String?>();
    when(
      () => storage.read(SecureStorageKeys.sessionToken),
    ).thenAnswer((_) => read.future);
    when(
      () => storage.read(SecureStorageKeys.refreshToken),
    ).thenAnswer((_) async => 'r');

    final reload = session.reload();
    await session.updateTokens(
      generation: session.generation,
      sessionToken: 'a2',
      refreshToken: 'r2',
    );
    read.complete('a');
    await reload;

    expect(session.sessionToken, 'a2');
    expect(session.refreshToken, 'r2');
  });

  test('reload() while signed out leaves the tokens out of memory', () async {
    await session.markAuthenticated(sessionToken: 'a');
    await session.signOut();
    // A delete that did not land leaves the old token in storage.
    when(() => storage.read(any())).thenAnswer((_) async => 'a');

    await session.reload();

    expect(session.sessionToken, isNull);
    expect(session.refreshToken, isNull);
  });

  test(
    'a resume while sign-out is running does not reload the old token',
    () async {
      await session.markAuthenticated(sessionToken: 'a', refreshToken: 'r');
      // Storage still holds the old tokens until the hooks finish.
      when(
        () => storage.read(SecureStorageKeys.sessionToken),
      ).thenAnswer((_) async => 'a');
      when(
        () => storage.read(SecureStorageKeys.refreshToken),
      ).thenAnswer((_) async => 'r');
      final hook = Completer<void>();
      session.addSessionEndHook((_) => hook.future);

      final signOut = session.signOut();
      await session.reload();
      hook.complete();
      await signOut;

      expect(session.status, AuthStatus.unauthenticated);
      expect(session.sessionToken, isNull);
      expect(session.refreshToken, isNull);
    },
  );

  test('authStatusProvider follows the session', () async {
    final container = ProviderContainer(
      overrides: [sessionManagerProvider.overrideWithValue(session)],
    );
    addTearDown(container.dispose);
    expect(container.read(authStatusProvider), AuthStatus.unknown);

    await session.markAuthenticated(sessionToken: 'a');

    expect(container.read(authStatusProvider), AuthStatus.authenticated);
  });

  group('session-end hooks', () {
    test('run with the reason before listeners hear the sign-out', () async {
      final events = <String>[];
      await session.markAuthenticated(sessionToken: 'a');
      session
        ..addSessionEndHook((reason) async => events.add('hook:${reason.name}'))
        ..addListener(() => events.add('notified'));

      await session.signOut();
      expect(events, ['hook:user', 'notified']);

      events.clear();
      await session.markAuthenticated(sessionToken: 'b');
      events.clear();
      await session.expireSession();
      expect(events, ['hook:expired', 'notified']);
    });

    test('a throwing hook neither blocks sign-out nor later hooks', () async {
      final ran = <int>[];
      var notified = 0;
      session
        ..addSessionEndHook((_) async => throw StateError('boom'))
        ..addSessionEndHook((_) async => ran.add(2))
        ..addListener(() => notified++);

      await session.signOut();

      expect(ran, [2]);
      expect(notified, 1);
      expect(session.status, AuthStatus.unauthenticated);
    });

    test('run before the stored tokens are deleted', () async {
      final events = <String>[];
      when(() => storage.delete(any())).thenAnswer((invocation) async {
        events.add('delete:${invocation.positionalArguments.first}');
      });
      await session.markAuthenticated(sessionToken: 'a');
      events.clear();
      session.addSessionEndHook((_) async => events.add('hook'));

      await session.signOut();

      expect(events.first, 'hook');
      expect(events, contains('delete:${SecureStorageKeys.sessionToken}'));
      expect(events.indexOf('hook'), lessThan(events.length - 1));
    });

    test('still run and notify when a storage delete throws', () async {
      await session.markAuthenticated(sessionToken: 'a');
      var hooks = 0;
      var notified = 0;
      session
        ..addSessionEndHook((_) async => hooks++)
        ..addListener(() => notified++);
      when(() => storage.delete(any())).thenThrow(StateError('disk full'));

      await expectLater(session.signOut(), throwsStateError);

      expect(hooks, 1);
      expect(notified, 1);
      expect(session.status, AuthStatus.unauthenticated);
    });

    test('an unregistered hook no longer runs', () async {
      var calls = 0;
      final unregister = session.addSessionEndHook((_) async => calls++);
      unregister();
      await session.signOut();
      expect(calls, 0);
    });
  });
}
