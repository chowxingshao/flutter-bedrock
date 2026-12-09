import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pulse.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host({
    required bool active,
    int? repeats = 3,
    bool disableAnimations = false,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppPulse(
            active: active,
            repeats: repeats,
            child: const SizedBox(width: 12, height: 12),
          ),
        ),
      ),
    ),
  );

  double scale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(AppPulse),
          matching: find.byType(Transform),
        ),
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('pulses while active and settles after the repeats', (
    tester,
  ) async {
    await tester.pumpWidget(host(active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), greaterThan(1.0));
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('inactive: never pulses', (tester) async {
    await tester.pumpWidget(host(active: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('repeats: null runs until inactive, then eases back to 1', (
    tester,
  ) async {
    await tester.pumpWidget(host(active: true, repeats: null));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(host(active: false, repeats: null));
    await tester.pumpAndSettle();
    expect(scale(tester), 1.0);
  });

  testWidgets('false → true restarts a finished pulse', (tester) async {
    await tester.pumpWidget(host(active: true, repeats: 1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(active: false, repeats: 1));
    await tester.pumpWidget(host(active: true, repeats: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), greaterThan(1.0));
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: stays still', (tester) async {
    await tester.pumpWidget(host(active: true, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), 1.0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
