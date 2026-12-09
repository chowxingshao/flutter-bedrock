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

  Duration opacityDuration(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(AppScaffold),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .duration;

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
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, ambient);
  });
}
