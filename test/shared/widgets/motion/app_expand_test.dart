import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_expand.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Test helper: a positional flag keeps the call sites short.
  // ignore: avoid_positional_boolean_parameters
  Widget host(bool expanded, {bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            AppExpand(
              expanded: expanded,
              child: const SizedBox(
                height: 100,
                child: TextField(
                  decoration: InputDecoration(labelText: 'Body'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(AppExpand)).height;

  testWidgets('starts in its state without animating', (tester) async {
    await tester.pumpWidget(host(false));
    expect(height(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
  });

  testWidgets('animates the height when toggled', (tester) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(height(tester), 100);
  });

  testWidgets('a collapsed child keeps its state', (tester) async {
    await tester.pumpWidget(host(true));
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('a collapsed child is out of semantics and focus', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(true));
    expect(find.bySemanticsLabel('Body'), findsOneWidget);
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Body'), findsNothing);
    final excludeFocus = tester.widget<ExcludeFocus>(
      find.descendant(
        of: find.byType(AppExpand),
        matching: find.byType(ExcludeFocus, skipOffstage: false),
        skipOffstage: false,
      ),
    );
    expect(excludeFocus.excluding, isTrue);
    handle.dispose();
  });

  testWidgets('reduced motion: snaps', (tester) async {
    await tester.pumpWidget(host(false, disableAnimations: true));
    await tester.pumpWidget(host(true, disableAnimations: true));
    await tester.pump();
    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion turning on mid-animation snaps to the end', (
    tester,
  ) async {
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpWidget(host(true, disableAnimations: true));
    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
