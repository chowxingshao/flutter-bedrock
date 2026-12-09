import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';

void main() {
  Future<BuildContext> pumpContext(
    WidgetTester tester, {
    required bool disableAnimations,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return captured;
  }

  group('AppMotion.resolve (Motor path)', () {
    testWidgets('returns the given motion when motion is not reduced', (
      tester,
    ) async {
      final context = await pumpContext(tester, disableAnimations: false);
      expect(AppMotion.resolve(context, AppMotion.press), AppMotion.press);
    });

    testWidgets('returns NoMotion when motion is reduced', (tester) async {
      final context = await pumpContext(tester, disableAnimations: true);
      expect(AppMotion.resolve(context, AppMotion.press), isA<NoMotion>());
    });
  });

  group('native-transition resolvers', () {
    testWidgets('pass through the given value when motion is not reduced', (
      tester,
    ) async {
      final context = await pumpContext(tester, disableAnimations: false);
      expect(
        AppMotion.duration(context, AppDuration.moderate),
        AppDuration.moderate,
      );
      expect(
        AppMotion.fade(context, AppDuration.moderate),
        AppDuration.moderate,
      );
      expect(AppMotion.offset(context, const Offset(0, 1)), const Offset(0, 1));
      expect(AppMotion.curve(context, AppCurve.overshoot), AppCurve.overshoot);
    });

    testWidgets('return their reduced value when motion is reduced', (
      tester,
    ) async {
      final context = await pumpContext(tester, disableAnimations: true);
      expect(AppMotion.duration(context, AppDuration.moderate), Duration.zero);
      expect(AppMotion.fade(context, AppDuration.moderate), AppDuration.micro);
      expect(AppMotion.offset(context, const Offset(0, 1)), Offset.zero);
      expect(AppMotion.curve(context, AppCurve.overshoot), AppCurve.enter);
    });
  });

  group('motion tokens', () {
    test('stagger is on the duration scale', () {
      expect(AppDuration.stagger, const Duration(milliseconds: 60));
      expect(AppMotion.stagger, AppDuration.stagger);
    });

    test('scales and shake distance', () {
      expect(AppScale.pressSubtle, 0.98);
      expect(AppScale.press, 0.96);
      expect(AppScale.pressStrong, 0.92);
      expect(AppScale.pop, 1.2);
      expect(AppScale.pulse, 1.12);
      expect(AppScale.swapIn, 0.8);
      expect(AppScale.dialogIn, 0.94);
      expect(AppMotion.shakeDistance, 8.0);
    });
  });
}
