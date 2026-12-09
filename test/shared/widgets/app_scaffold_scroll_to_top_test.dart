import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  Widget page() => AppScaffold(
    title: 'Page',
    body: ListView(
      children: [
        for (var i = 0; i < 60; i++) SizedBox(height: 50, child: Text('$i')),
      ],
    ),
  );

  AnimatedOpacity buttonOpacity(WidgetTester tester) =>
      tester.widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(AppScaffold),
          matching: find.byType(AnimatedOpacity),
        ),
      );

  Duration opacityDuration(WidgetTester tester) =>
      buttonOpacity(tester).duration;

  testWidgets('scroll-to-top animates in normally', (tester) async {
    await pumpApp(tester, page());
    expect(opacityDuration(tester), AppDuration.normal);
  });

  testWidgets('reduced motion: scroll-to-top appears instantly', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, page());
    expect(opacityDuration(tester), Duration.zero);
    // pumpApp's theme leaves one ambient ticker running; measure against it.
    final ambient = tester.binding.transientCallbackCount;
    expect(buttonOpacity(tester).opacity, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, ambient);
    // The button is there and fully opaque on this frame.
    expect(buttonOpacity(tester).opacity, 1);
    expect(find.byTooltip('Scroll to top'), findsOneWidget);
    expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);
  });
}
