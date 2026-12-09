import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/splash_gate.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

/// Optional intro example, outside the default navigation.
/// Wire its completion gate into your own startup flow if the product needs it.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  var _started = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoaded(LottieComposition composition) {
    if (_started) return;
    _started = true;
    _controller.duration = composition.duration;
    // Reduced motion: hold the intro's last frame and move on at once.
    if (context.reduceMotion) {
      _controller.value = 1;
      ref.read(splashGateProvider).markComplete();
      return;
    }
    _controller.forward().whenComplete(() {
      if (mounted) ref.read(splashGateProvider).markComplete();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    // A raw Scaffold, not AppScaffold: this screen only needs the brand
    // gradient backdrop behind the intro animation — AppScaffold's app bar and
    // page padding would add chrome this bare splash screen doesn't want.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: colors.brandGradient),
        child: Center(
          child: SizedBox(
            width: 240, // token-ok: fixed splash animation size, not spacing
            child: Lottie.asset(
              'assets/animations/app_splash.json',
              controller: _controller,
              onLoaded: _onLoaded,
            ),
          ),
        ),
      ),
    );
  }
}
