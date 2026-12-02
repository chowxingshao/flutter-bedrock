import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

/// A deep link replaces the stack, so the linked page is the only one: every
/// way of leaving it must land on Home instead of popping nothing.
void main() {
  testWidgets('deleting a linked item returns Home', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/1');
    expect(currentLocation(router), '/items/1');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this item?'), findsWidgets);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(currentLocation(router), '/home');
    expect(find.text('Desk lamp'), findsNothing);
    expect(find.text('Notebook'), findsOneWidget);
  });

  testWidgets('saving a linked edit form returns Home', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/1/edit');
    expect(currentLocation(router), '/items/1/edit');
    await tester.enterText(find.byType(TextFormField).first, 'Reading lamp');
    await tester.pump();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(currentLocation(router), '/home');
    expect(find.text('Reading lamp'), findsOneWidget);
  });

  testWidgets('discarding a linked edit form returns Home', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/1/edit');
    await tester.enterText(find.byType(TextFormField).first, 'Reading lamp');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(currentLocation(router), '/home');
    expect(find.text('Desk lamp'), findsOneWidget);
  });

  testWidgets('a linked item has an app-bar back button to Home', (
    tester,
  ) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/1');
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });

  testWidgets('a dirty linked form asks before its app-bar back goes Home', (
    tester,
  ) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/1/edit');
    await tester.enterText(find.byType(TextFormField).first, 'Reading lamp');
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/1/edit');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });

  testWidgets('a pushed item still pops back to the list', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await tester.tap(find.text('Notebook'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/2');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
    expect(find.text('Notebook'), findsOneWidget);
  });
}
