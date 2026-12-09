import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

void main() {
  Widget opener() => Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () =>
            showAppConfirmDialog(context, title: 'T', message: 'M'),
        child: const Text('open'),
      ),
    ),
  );

  double dialogScale(WidgetTester tester) => tester
      .widget<ScaleTransition>(
        find.descendant(
          of: find.byType(AppDialogLayout),
          matching: find.byType(ScaleTransition),
        ),
      )
      .scale
      .value;

  testWidgets('AppDialogMotion.of: house timing normally, zero when reduced', (
    tester,
  ) async {
    late AnimationStyle normal;
    late AnimationStyle reduced;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Builder(
              builder: (context) {
                normal = AppDialogMotion.of(context);
                return const SizedBox();
              },
            ),
            MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (context) {
                  reduced = AppDialogMotion.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
    expect(normal.duration, AppDuration.moderate);
    expect(normal.reverseDuration, AppDuration.fast);
    expect(reduced.duration, Duration.zero);
    expect(reduced.reverseDuration, Duration.zero);
  });

  testWidgets('a dialog scales in from AppScale.dialogIn normally', (
    tester,
  ) async {
    await pumpApp(tester, Scaffold(body: opener()));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(dialogScale(tester), lessThan(1.0));
    expect(dialogScale(tester), greaterThanOrEqualTo(AppScale.dialogIn));
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: a dialog appears at full scale at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, Scaffold(body: opener()));
    await tester.tap(find.text('open'));
    await tester.pump();
    expect(find.byType(AppDialogLayout), findsOneWidget);
    expect(dialogScale(tester), 1.0);
    // The route is already fully in: no entrance left to run.
    final route = ModalRoute.of(tester.element(find.byType(AppDialogLayout)))!;
    expect(route.animation!.status, AnimationStatus.completed);
  });
}
