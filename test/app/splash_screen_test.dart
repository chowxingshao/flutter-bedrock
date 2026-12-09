import 'package:flutter_bedrock/app/router/splash_gate.dart';
import 'package:flutter_bedrock/app/screens/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

import '../support/pump_app.dart';

void main() {
  testWidgets('reduced motion: completes the gate without playing the intro', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, const SplashScreen(), settle: false);
    // The composition loads asynchronously from the asset bundle.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      final gate = ProviderScope.containerOf(
        tester.element(find.byType(SplashScreen)),
      ).read(splashGateProvider);
      if (gate.isComplete) break;
    }
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SplashScreen)),
    );
    expect(container.read(splashGateProvider).isComplete, isTrue);
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.controller!.value, 1.0);
    expect(lottie.controller!.isAnimating, isFalse);
  });
}
