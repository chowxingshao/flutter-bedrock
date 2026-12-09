import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_count_up.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('shows the value on mount without from', (tester) async {
    await tester.pumpWidget(host(const AppCountUp(value: 42)));
    expect(find.text('42'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('counts from `from` on mount and lands on the value', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final mid = int.parse(tester.widget<Text>(find.byType(Text)).data!);
    expect(mid, inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('a new value mid-count retargets', (tester) async {
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpWidget(host(const AppCountUp(value: 50, from: 0)));
    await tester.pumpAndSettle();
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('uses format', (tester) async {
    await tester.pumpWidget(
      host(AppCountUp(value: 3, format: (v) => '${v.toStringAsFixed(1)} pts')),
    );
    expect(find.text('3.0 pts'), findsOneWidget);
  });

  testWidgets('semantics expose only the final value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const AppCountUp(value: 100, from: 0)));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getSemantics(find.byType(AppCountUp)).label, '100');
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('reduced motion: jumps to the value', (tester) async {
    await tester.pumpWidget(
      host(const AppCountUp(value: 100, from: 0), disableAnimations: true),
    );
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
  });
}
