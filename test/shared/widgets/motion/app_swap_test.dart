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

  Finder scales() => find.descendant(
    of: find.byType(AppSwap),
    matching: find.byType(ScaleTransition),
  );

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
    expect(
      find.ancestor(of: find.text('on'), matching: scales()),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: find.text('off'), matching: scales()),
      findsNothing,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: a micro cross-fade, no scale', (tester) async {
    await tester.pumpWidget(host(false, 'off', disableAnimations: true));
    await tester.pumpWidget(host(true, 'on', disableAnimations: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(scales(), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('off'), findsNothing);
  });
}
