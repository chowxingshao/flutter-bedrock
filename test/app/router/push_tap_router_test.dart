import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/push_tap_router.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/pump_router.dart';

class _Source implements PushTapSource {
  final taps = PendingTapStream();
  @override
  Future<void> init() async {}
  @override
  PushTap? takePendingTap() => taps.takePending();
  @override
  Stream<PushTap> get onNotificationTap => taps.stream;
}

GoRouter _router() => GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(path: '/home', builder: (_, _) => const Text('home')),
    GoRoute(
      path: '/items/:id',
      builder: (_, s) => Text('item ${s.pathParameters['id']}'),
    ),
  ],
);

PushTap _tap(String link) => PushTap({'deepLink': link});

void main() {
  testWidgets('a tap handled before the first route waits for it', (
    tester,
  ) async {
    final router = _router();
    final source = _Source()..taps.add(_tap('/items/1'));
    final pushRouter = PushTapRouter(
      source: source,
      router: router,
      logger: AppLogger(),
    );
    addTearDown(pushRouter.dispose);
    expect(router.routerDelegate.currentConfiguration.isEmpty, isTrue);
    pushRouter.start();

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('item 1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('with two early taps the latest wins', (tester) async {
    final router = _router();
    final source = _Source();
    final pushRouter = PushTapRouter(
      source: source,
      router: router,
      logger: AppLogger(),
    );
    addTearDown(pushRouter.dispose);
    pushRouter.start();
    expect(router.routerDelegate.currentConfiguration.isEmpty, isTrue);
    source.taps
      ..add(_tap('/items/1'))
      ..add(_tap('/items/2'));

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('item 2'), findsOneWidget);
    expect(find.text('item 1'), findsNothing);
  });

  group('openLocation', () {
    testWidgets('pushes a non-tab route so Back returns', (tester) async {
      final router = await pumpRouter(tester, '/home');

      PushTapRouter.openLocation(router, '/items/1');
      await tester.pumpAndSettle();
      expect(currentLocation(router), '/items/1');

      router.pop();
      await tester.pumpAndSettle();
      expect(currentLocation(router), '/home');
    });

    testWidgets('goes to a shell tab', (tester) async {
      final router = await pumpRouter(tester, '/home');

      PushTapRouter.openLocation(router, '/settings');
      await tester.pumpAndSettle();

      expect(currentLocation(router), '/settings');
      expect(router.canPop(), isFalse);
    });
  });
}
