import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Object? trigger, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppPop(
            trigger: trigger,
            child: const SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    ),
  );

  double scale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(AppPop),
          matching: find.byType(Transform),
        ),
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('does not play on first build', (tester) async {
    await tester.pumpWidget(host(false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(scale(tester), 1.0);
  });

  testWidgets('pops above 1 when the trigger changes, then settles at 1', (
    tester,
  ) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(tester), greaterThan(1.05));
    await tester.pumpAndSettle();
    expect(scale(tester), closeTo(1.0, 0.0001));
  });

  testWidgets('rebuilding with an equal trigger does not play', (tester) async {
    await tester.pumpWidget(host(true));
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion: stays at rest', (tester) async {
    await tester.pumpWidget(host(false, disableAnimations: true));
    await tester.pumpWidget(host(true, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
