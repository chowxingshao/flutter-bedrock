import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

void main() {
  Future<void> openEdit(WidgetTester tester) async {
    final router = await pumpRouter(tester, '/home');
    unawaited(router.push<bool>('/items/1/edit'));
    await tester.pumpAndSettle();
  }

  testWidgets('leaving an untouched form does not ask', (tester) async {
    await openEdit(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit item'), findsNothing);
  });

  testWidgets('an edit asks; undoing the edit does not', (tester) async {
    await openEdit(tester);
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'Desk lamp 2');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Desk lamp');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit item'), findsNothing);
  });

  testWidgets('saving leaves without asking', (tester) async {
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Desk lamp 2');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Desk lamp 2'), findsOneWidget);
  });
}
