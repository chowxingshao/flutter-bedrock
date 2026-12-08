import 'package:flutter_bedrock/core/analytics/analytics_user_binding.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/fakes.dart';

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
  test('sets the opaque id on sign-in and clears it on sign-out', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    final binding = AnalyticsUserBinding(
      session: session,
      analytics: analytics,
    )..start();
    addTearDown(binding.dispose);
    expect(analytics.userIds, [null]);

    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    expect(analytics.userIds, [null, 'u1']);

    await session.signOut();
    expect(analytics.userIds, [null, 'u1', null]);
    expect(analytics.userIds, isNot(contains(fakeUser.email)));
    expect(analytics.userIds, isNot(contains(fakeUser.displayName)));
  });

  test('keeps the last id while signed in without a loaded user', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    final binding = AnalyticsUserBinding(
      session: session,
      analytics: analytics,
    )..start();
    addTearDown(binding.dispose);
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    await session.markAuthenticated(sessionToken: 'b');
    expect(analytics.userIds, [null, 'u1']);
  });

  test('stops listening after dispose', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    AnalyticsUserBinding(session: session, analytics: analytics)
      ..start()
      ..dispose();
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    expect(analytics.userIds, [null]);
  });
}
