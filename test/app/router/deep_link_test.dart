import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

/// Delivers [link] the way the engine does when the OS opens the app.
Future<void> openLink(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': link, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a scheme link opens an item', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/2');
    expect(currentLocation(router), '/items/2');
    expect(find.text('Notebook'), findsOneWidget);
  });

  testWidgets('an https link opens an item', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'https://links.example.com/items/1');
    expect(currentLocation(router), '/items/1');
    expect(find.text('Desk lamp'), findsOneWidget);
  });

  testWidgets('a link restores list filters', (tester) async {
    final router = await pumpRouter(tester, '/settings');
    await openLink(tester, 'bedrock://app/home?q=Desk');
    expect(currentLocation(router), '/home?q=Desk');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
  });

  testWidgets('a protected link asks to sign in first', (tester) async {
    final router = await pumpRouter(tester, '/home', authEnabled: true);
    await openLink(tester, 'bedrock://app/items/1/edit');
    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/items/1/edit')}',
    );
  });

  testWidgets('an unknown link shows the not-found page', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/nowhere');
    expect(find.text('Page not found'), findsWidgets);
    await tester.tap(find.text('Go home'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });
}
