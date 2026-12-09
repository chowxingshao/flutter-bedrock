import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/motion_recipes.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  Widget page({bool reduce = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: const Scaffold(body: SingleChildScrollView(child: MotionRecipes())),
  );

  testWidgets('the flip card turns to its back face', (tester) async {
    await pumpApp(tester, page());
    expect(find.text('Back'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('reduced motion: the flip is instant', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('the success check redraws on demand', (tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: the check is drawn at once', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    final painter = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byKey(const ValueKey('success-check')),
            matching: find.byType(CustomPaint),
          ),
        )
        .first
        .painter!;
    // The draw animation is already complete (no replay from 0).
    // ignore: avoid_dynamic_calls, the painter class is private
    expect((painter as dynamic).progress.value, 1.0);
  });
}
