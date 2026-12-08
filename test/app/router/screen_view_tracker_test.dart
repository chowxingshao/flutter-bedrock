import 'dart:async';

import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/router/screen_view_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/pump_router.dart';

void main() {
  testWidgets('reports route patterns, never filled-in paths or queries', (
    tester,
  ) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    final tracker = ScreenViewTracker(router: router, analytics: analytics)
      ..start();
    addTearDown(tracker.dispose);
    expect(analytics.screens, ['/home']);

    unawaited(router.push(Routes.itemPath('1')));
    await tester.pumpAndSettle();
    router.go(Routes.itemPath('2'));
    await tester.pumpAndSettle();
    router.go('${Routes.home}?q=lamp');
    await tester.pumpAndSettle();
    router.go('${Routes.home}?q=desk');
    await tester.pumpAndSettle();
    router.go(Routes.settings);
    await tester.pumpAndSettle();

    expect(analytics.screens, [
      '/home',
      '/items/:id',
      '/items/:id',
      '/home',
      '/settings',
    ]);
    expect(analytics.screens.join(), isNot(contains('lamp')));
  });

  testWidgets('reports nothing after dispose', (tester) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    ScreenViewTracker(router: router, analytics: analytics)
      ..start()
      ..dispose();
    router.go(Routes.settings);
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home']);
  });

  testWidgets('the not-found page is not reported', (tester) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    final tracker = ScreenViewTracker(router: router, analytics: analytics)
      ..start();
    addTearDown(tracker.dispose);
    router.go('/no-such-page');
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home']);
  });
}
