import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_shake.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const box = SizedBox(key: ValueKey('box'), width: 100, height: 40);

  Widget host(
    Object? trigger, {
    bool disableAnimations = false,
    Widget child = box,
  }) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: AppShake(trigger: trigger, child: child),
        ),
      ),
    ),
  );

  double x(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(const ValueKey('box'))).dx;

  testWidgets('does not play on first build', (tester) async {
    await tester.pumpWidget(host(0));
    final rest = x(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(x(tester), rest);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('plays when the trigger changes and settles at rest', (
    tester,
  ) async {
    await tester.pumpWidget(host(0));
    await tester.pumpAndSettle();
    final rest = x(tester);
    await tester.pumpWidget(host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(x(tester), isNot(rest));
    await tester.pumpAndSettle();
    expect(x(tester), rest);
  });

  testWidgets('rebuilding with an equal trigger does not play', (tester) async {
    await tester.pumpWidget(host(1));
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a change mid-shake restarts it', (tester) async {
    await tester.pumpWidget(host(0));
    await tester.pumpWidget(host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(host(2));
    await tester.pump();
    // 350 ms after the restart; without a restart it would have ended
    // 100 ms after the second change (400 ms total).
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: never moves', (tester) async {
    await tester.pumpWidget(host(0, disableAnimations: true));
    final rest = x(tester);
    await tester.pumpWidget(host(1, disableAnimations: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(x(tester), rest);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("a replay keeps the child's state", (tester) async {
    const field = SizedBox(
      key: ValueKey('box'),
      width: 200,
      child: TextField(),
    );
    await tester.pumpWidget(host(0, child: field));
    await tester.enterText(find.byType(TextField), 'typed');
    await tester.pumpWidget(host(1, child: field));
    await tester.pumpAndSettle();
    expect(find.text('typed'), findsOneWidget);
  });
}
