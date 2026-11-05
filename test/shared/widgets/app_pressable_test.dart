import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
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

  Finder transformUnderPressable() => find.descendant(
    of: find.byType(AppPressable),
    matching: find.byType(Transform),
  );

  double scaleOf(WidgetTester tester) {
    final transform = tester.widget<Transform>(transformUnderPressable());
    return transform.transform.storage[0];
  }

  testWidgets('scales down on press-down, back to 1 on release', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          intensity: AppPressIntensity.moderate,
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    expect(scaleOf(tester), 1.0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(0.96, 0.01));

    await gesture.up();
    await tester.pumpAndSettle();
    // A snappy spring may overshoot slightly before settling — assert on the
    // settled value, not an exact 1.0.
    expect(scaleOf(tester), closeTo(1.0, 0.001));
    expect(taps, 1);
  });

  testWidgets('mid-press scale is strictly below 1', (tester) async {
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    // One pump to let the pressed state reach the widget tree, a second to
    // advance the spring by a real duration.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(scaleOf(tester), lessThan(1.0));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('drag off-screen cancels the press, scale returns to 1', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(scaleOf(tester), lessThan(1.0));

    await gesture.moveTo(const Offset(-500, -500));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(1.0, 0.001));
  });

  testWidgets('a disabled (null onTap) target never scales', (tester) async {
    await tester.pumpWidget(
      host(const AppPressable.ink(child: SizedBox(width: 100, height: 40))),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(scaleOf(tester), 1.0);
    await gesture.up();
  });

  testWidgets('re-press mid-release never snaps back to 1 first', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(AppPressable));

    final g1 = await tester.startGesture(center);
    await tester.pumpAndSettle();
    expect(scaleOf(tester), lessThan(1.0));
    await g1.up();

    // Let the release spring move partway back toward 1, but not settle.
    await tester.pump(const Duration(milliseconds: 16));
    final midRelease = scaleOf(tester);
    expect(midRelease, greaterThan(0.96));
    expect(midRelease, lessThan(1.0));

    // Re-press mid-release: the value must continue from here, never
    // jumping to 1 first (Motor retargets with velocity preserved).
    final g2 = await tester.startGesture(center);
    var sawFullyReleased = false;
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 4));
      if (scaleOf(tester) >= 0.999) sawFullyReleased = true;
    }
    expect(sawFullyReleased, isFalse);
    await g2.up();
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: first pump renders at scale 1, no press dip', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
        disableAnimations: true,
      ),
    );
    // No Transform at all — the reduced-motion short-circuit returns the
    // child directly.
    expect(transformUnderPressable(), findsNothing);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    await tester.pump();
    expect(transformUnderPressable(), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the child subtree is never rebuilt across a press cycle', (
    tester,
  ) async {
    var builds = 0;
    await tester.pumpWidget(
      host(
        AppPressable.ink(
          onTap: () {},
          child: _CountingChild(() => builds++),
        ),
      ),
    );
    expect(builds, 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppPressable)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(builds, 1);
  });
}
