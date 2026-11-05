import 'package:flutter_bedrock/shared/widgets/app_reveal/app_reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingChild extends StatelessWidget {
  const _CountingChild(this.onBuild);

  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return const SizedBox(width: 100, height: 40);
  }
}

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

  // Scoped to descendants of AppReveal — MaterialApp's own initial-route page
  // transition also builds a FadeTransition, which an unscoped `find.byType`
  // would pick up ahead of the one under test.
  Finder fadeTransitions() => find.descendant(
    of: find.byType(AppReveal),
    matching: find.byType(FadeTransition),
  );

  double opacityAt(WidgetTester tester, [int index = 0]) => tester
      .widgetList<FadeTransition>(fadeTransitions())
      .elementAt(index)
      .opacity
      .value;

  testWidgets('after pumpAndSettle, child is fully opaque and in place', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AppReveal(child: Text('hello'))));
    await tester.pumpAndSettle();
    expect(opacityAt(tester), 1.0);
    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('mid-reveal opacity is strictly below 1', (tester) async {
    await tester.pumpWidget(host(const AppReveal(child: Text('hello'))));
    // One pump lets the delayed play-start reach the controller, a second
    // advances it by a real duration.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(opacityAt(tester), lessThan(1.0));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'reduced motion: first pump renders the child fully visible, no effect subtree',
    (tester) async {
      await tester.pumpWidget(
        host(const AppReveal(child: Text('hello')), disableAnimations: true),
      );
      expect(find.byType(Animate), findsNothing);
      expect(find.text('hello'), findsOneWidget);
    },
  );

  testWidgets('AppReveal.list staggers — the second child lags the first', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const AppReveal.list(
          children: [Text('one'), Text('two')],
        ),
      ),
    );
    // A bare pump only mounts the timers; a real-duration pump establishes the
    // ticker's baseline frame (elapsed 0 relative to *that* frame) — genuine
    // progress only shows up on the pump after that.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 15));
    await tester.pump(const Duration(milliseconds: 15));
    final first = opacityAt(tester);
    final second = opacityAt(tester, 1);
    expect(first, greaterThan(0.0));
    expect(second, lessThan(first));
    await tester.pumpAndSettle();
    expect(opacityAt(tester), 1.0);
    expect(opacityAt(tester, 1), 1.0);
  });

  testWidgets('the child subtree is never rebuilt across the reveal', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      host(AppReveal(child: _CountingChild(() => builds++))),
    );
    expect(builds, 1);

    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();

    expect(builds, 1);
  });
}
