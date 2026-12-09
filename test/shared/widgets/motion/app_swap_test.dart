import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_swap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Object? value, String text, {bool disableAnimations = false}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppSwap(value: value, child: Text(text)),
            ),
          ),
        ),
      );

  /// The scale the switcher applies to the child showing [text].
  double scaleOf(WidgetTester tester, String text) => tester
      .widget<ScaleTransition>(
        find.ancestor(
          of: find.text(text),
          matching: find.descendant(
            of: find.byType(AppSwap),
            matching: find.byType(ScaleTransition),
          ),
        ),
      )
      .scale
      .value;

  testWidgets('a new value swaps with both children briefly present', (
    tester,
  ) async {
    await tester.pumpWidget(host(false, 'off'));
    await tester.pumpWidget(host(true, 'on'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('off'), findsOneWidget);
    expect(find.text('on'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('off'), findsNothing);
    expect(find.text('on'), findsOneWidget);
  });

  testWidgets('the same value updates in place without a transition', (
    tester,
  ) async {
    await tester.pumpWidget(host(1, 'first'));
    await tester.pumpWidget(host(1, 'second'));
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('only the incoming child scales', (tester) async {
    await tester.pumpWidget(host(false, 'off'));
    await tester.pumpWidget(host(true, 'on'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(scaleOf(tester, 'on'), lessThan(1));
    expect(scaleOf(tester, 'off'), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: a micro cross-fade, no scale', (tester) async {
    await tester.pumpWidget(host(false, 'off', disableAnimations: true));
    await tester.pumpWidget(host(true, 'on', disableAnimations: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(scaleOf(tester, 'on'), 1);
    expect(scaleOf(tester, 'off'), 1);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('off'), findsNothing);
  });

  testWidgets('the outgoing child keeps its state', (tester) async {
    Widget field(Object value) => MaterialApp(
      home: Scaffold(
        body: AppSwap(
          value: value,
          child: const TextField(),
        ),
      ),
    );
    await tester.pumpWidget(field(1));
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(field(2));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('turning reduced motion on keeps the child state', (
    tester,
  ) async {
    Widget field({required bool reduce}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: const MaterialApp(
        home: Scaffold(body: AppSwap(value: 1, child: TextField())),
      ),
    );
    await tester.pumpWidget(field(reduce: false));
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(field(reduce: true));
    expect(find.text('kept'), findsOneWidget);
  });
}
