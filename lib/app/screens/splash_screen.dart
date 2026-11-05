import 'package:flutter_bedrock/app/router/splash_gate.dart';
import 'package:flutter_bedrock/shared/theme/color_scheme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

/// Shown at startup while the session is restored. Plays the brand intro
/// animation once, then flips the [SplashGate] so the router redirects away
/// (home when signed in, login otherwise).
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
    _controller
      ..duration = composition.duration
      ..forward().whenComplete(() {
        if (mounted) ref.read(splashGateProvider).markComplete();
      });
  }

  @override
  Widget build(BuildContext context) {
    // Follow the user's chosen theme world (the persisted `AppColorScheme`)
    // for the splash backdrop, so it matches whatever palette they picked
    // rather than raw OS brightness. NB: the Android native splash still keys
    // off the OS light/dark setting (@color/splash_background), so if the
    // chosen world's brightness differs from the OS setting there can be a
    // brief colour jump at the native → Flutter handoff (see the changelog).
    final colors = ref.watch(colorSchemeControllerProvider).colors;

    // A raw Scaffold, not AppScaffold: this screen only needs the brand
    // gradient backdrop behind the intro animation — AppScaffold's app bar and
    // page padding would add chrome this bare splash screen doesn't want.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: colors.brandGradient),
        child: Center(
          child: SizedBox(
            width: 240,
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
