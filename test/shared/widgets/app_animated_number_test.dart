import 'package:flutter_bedrock/shared/widgets/app_animated_number/app_animated_number.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';

void main() {
  Widget host(
    Widget child, {
    bool disableAnimations = false,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );

  String textOf(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(
          of: find.byType(AppAnimatedNumber),
          matching: find.byType(Text),
        ),
      )
      .data!;

  testWidgets('settles at the target on the very first build, no count-up', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AppAnimatedNumber(value: 42)));
    expect(textOf(tester), '42');
    await tester.pump(const Duration(milliseconds: 16));
    expect(textOf(tester), '42');
    await tester.pumpAndSettle();
    expect(textOf(tester), '42');
  });

  testWidgets('animateOnFirstBuild counts up from 0 on mount', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const AppAnimatedNumber(value: 10, animateOnFirstBuild: true)),
    );
    expect(textOf(tester), '0');
    // A bare pump only mounts the ticker; a real-duration pump establishes
    // its baseline frame — genuine progress only shows up on the pump after
    // that (mirrors the Motor spring gotcha in app_pressable_test.dart).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final mid = int.parse(textOf(tester));
    expect(mid, greaterThanOrEqualTo(0));
    expect(mid, lessThan(10));
    await tester.pumpAndSettle();
    expect(textOf(tester), '10');
  });

  testWidgets(
    'counts to a new value when value changes after the first build',
    (
      tester,
    ) async {
      await tester.pumpWidget(host(const AppAnimatedNumber(value: 10)));
      expect(textOf(tester), '10');

      await tester.pumpWidget(host(const AppAnimatedNumber(value: 20)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final mid = int.parse(textOf(tester));
      expect(mid, greaterThan(10));
      expect(mid, lessThan(20));

      await tester.pumpAndSettle();
      expect(textOf(tester), '20');
    },
  );

  testWidgets('applies the format callback to the displayed value', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(AppAnimatedNumber(value: 12.5, format: (v) => v.toStringAsFixed(1))),
    );
    expect(textOf(tester), '12.5');
  });

  testWidgets('null value shows the placeholder, with no motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const AppAnimatedNumber(value: null, placeholder: '--')),
    );
    expect(textOf(tester), '--');
    expect(find.byType(SingleMotionBuilder), findsNothing);
  });

  testWidgets(
    'reduced motion renders the final value immediately, no SingleMotionBuilder',
    (tester) async {
      await tester.pumpWidget(
        host(const AppAnimatedNumber(value: 42), disableAnimations: true),
      );
      expect(textOf(tester), '42');
      expect(find.byType(SingleMotionBuilder), findsNothing);
    },
  );
}
