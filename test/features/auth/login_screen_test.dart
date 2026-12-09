import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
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

class _FailingAuth implements AuthRepository {
  @override
  FutureResult<CurrentUser> signIn(String email, String password) async =>
      const Failure(UnauthorizedException('bad credentials'));
  @override
  FutureResult<CurrentUser?> restore() => throw UnimplementedError();
  @override
  FutureResult<CurrentUser> loadCurrentUser() => throw UnimplementedError();
  @override
  FutureResult<void> signOut() => throw UnimplementedError();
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

  Future<void> pumpLogin(WidgetTester tester) => pumpApp(
    tester,
    const LoginScreen(),
    overrides: [
      sessionManagerProvider.overrideWithValue(
        SessionManager(_MemoryStorage()),
      ),
      authRepositoryProvider.overrideWithValue(_FailingAuth()),
    ],
  );

  double fieldX(WidgetTester tester) =>
      tester.getTopLeft(find.byType(AppTextField).first).dx;

  testWidgets('a failed sign-in shakes the fields and shows the error', (
    tester,
  ) async {
    await pumpLogin(tester);
    final rest = fieldX(tester);
    await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
    await tester.enterText(find.byType(TextFormField).last, 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(fieldX(tester), isNot(rest));
    await tester.pumpAndSettle();
    expect(fieldX(tester), rest);
    // The meaning is in the text, never the motion alone.
    expect(
      find.text('Could not complete this request. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('a validation failure does not shake', (tester) async {
    await pumpLogin(tester);
    final rest = fieldX(tester);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(fieldX(tester), rest);
  });
}
