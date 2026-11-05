import 'package:flutter_bedrock/shared/widgets/feedback/app_skeletonizer_scope.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skeletonizer/skeletonizer.dart';

void main() {
  Future<SkeletonizerConfigData> pumpConfig(
    WidgetTester tester, {
    required bool disableAnimations,
  }) async {
    late BuildContext capturedContext;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: MaterialApp(
          home: AppSkeletonizerScope(
            child: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
    return SkeletonizerConfig.of(capturedContext);
  }

  testWidgets('uses a static effect under reduced motion', (tester) async {
    final config = await pumpConfig(tester, disableAnimations: true);
    expect(config.effect, isA<SolidColorEffect>());
  });

  testWidgets('uses a shimmer effect when motion is not reduced', (
    tester,
  ) async {
    final config = await pumpConfig(tester, disableAnimations: false);
    expect(config.effect, isA<ShimmerEffect>());
  });

  testWidgets(
    'AppListSkeleton bones its placeholders and settles immediately under '
    'reduced motion',
    (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: AppSkeletonizerScope(child: AppListSkeleton(itemCount: 2)),
          ),
        ),
      );

      expect(find.byWidgetPredicate((w) => w is Bone), findsNWidgets(2));
      // The static effect has no ticker running — settles immediately
      // instead of hanging on a looping shimmer.
      await tester.pumpAndSettle();
    },
  );

  testWidgets('AppListSkeleton keeps a shimmer ticker running when motion '
      'is not reduced', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: MaterialApp(
          home: AppSkeletonizerScope(child: AppListSkeleton(itemCount: 2)),
        ),
      ),
    );

    expect(find.byWidgetPredicate((w) => w is Bone), findsNWidgets(2));
    // The shimmer loops forever — never pumpAndSettle (it would hang).
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
  });
}
