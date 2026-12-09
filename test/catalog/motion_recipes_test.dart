import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/motion_recipes.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

void main() {
  Widget page({bool reduce = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: const Scaffold(body: SingleChildScrollView(child: MotionRecipes())),
  );

  // How much of the check is drawn (0..1). The painter class is private, so
  // it is read dynamically.
  double drawn(WidgetTester tester) {
    final painter = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byKey(const ValueKey('success-check')),
            matching: find.byType(CustomPaint),
          ),
        )
        .first
        .painter!;
    // ignore: avoid_dynamic_calls, the painter class is private
    return (painter as dynamic).progress.value as double;
  }

  // cos(angle) of the card's Y rotation: 1 at rest, 0 at a quarter turn.
  double flipCos(WidgetTester tester) => tester
      .widget<Transform>(
        find
            .descendant(
              of: find.byKey(const ValueKey('flip-card')),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .storage[0];

  testWidgets('the flip card turns to its back face', (tester) async {
    await pumpApp(tester, page());
    expect(find.text('Back'), findsNothing);
    expect(flipCos(tester), 1.0);
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-flip: turned away from rest but not yet past the quarter turn.
    expect(flipCos(tester), allOf(lessThan(1.0), greaterThan(0.0)));
    expect(find.text('Back'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('reduced motion: the flip is instant', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.byKey(const ValueKey('flip-card')));
    await tester.pump();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('the recipes are labelled for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, page());
    expect(find.bySemanticsLabel('Success'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Card front')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the success check redraws on demand', (tester) async {
    await pumpApp(tester, page());
    expect(drawn(tester), 1.0);
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(drawn(tester), allOf(greaterThan(0.0), lessThan(1.0)));
    await tester.pumpAndSettle();
    expect(drawn(tester), 1.0);
  });

  testWidgets('reduced motion: the check is drawn at once', (tester) async {
    await pumpApp(tester, page(reduce: true));
    await tester.tap(find.text('Animate').last);
    await tester.pump();
    // Without the reduced branch the replay restarts from 0 on this frame
    // (see the normal-motion test, where the same tap does land).
    expect(drawn(tester), 1.0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(drawn(tester), 1.0);
  });
}
