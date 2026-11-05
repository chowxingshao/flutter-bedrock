import 'package:flutter_bedrock/app/router/route_guards.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/router/splash_gate.dart';
import 'package:flutter_bedrock/app/screens/home_screen.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/app/screens/splash_screen.dart';
import 'package:flutter_bedrock/app/shell/main_shell.dart';
import 'package:flutter_bedrock/app/shell/shell_branch_container.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/navigation/push_back_controller.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/_template/presentation/screens/example_screen.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The app's [GoRouter], exposed as a provider so it can read the session and
/// be overridden in tests.
///
/// The authenticated area lives in a [StatefulShellRoute] (the bottom-nav
/// tabs); the `_template` example screen is pushed over it.
/// `refreshListenable` merges the [SessionManager] and [SplashGate], so
/// auth-driven redirects happen automatically once the splash intro has
/// played.
final goRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionManagerProvider);
  final splashGate = ref.watch(splashGateProvider);
  final onboardingComplete =
      ref.watch(keyValueStoreProvider).getBool(PrefKeys.onboardingComplete) ??
      false;

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: Listenable.merge([session, splashGate]),
    observers: [PushBackRouteObserver(ref.watch(pushBackControllerProvider))],
    redirect: (context, state) => guardRedirect(
      session,
      state,
      onboardingComplete: onboardingComplete,
      splashComplete: splashGate.isComplete,
    ),
    routes: [
      GoRoute(
        path: Routes.splash,
        name: Routes.splashName,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.login,
        name: Routes.loginName,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        name: Routes.forgotPasswordName,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: Routes.otpVerification,
        name: Routes.otpVerificationName,
        builder: (context, state) =>
            OtpVerificationScreen(email: state.extra! as String),
      ),
      GoRoute(
        path: Routes.resetPassword,
        name: Routes.resetPasswordName,
        builder: (context, state) {
          final args = state.extra! as ({String email, String code});
          return ResetPasswordScreen(email: args.email, code: args.code);
        },
      ),
      // Authenticated bottom-nav shell. Uses the base constructor (not
      // `.indexedStack`) with a custom `navigatorContainerBuilder` —
      // `shellBranchContainer` reproduces the default IndexedStack/Offstage/
      // TickerMode wiring exactly, and adds the out-then-in tab fade.
      StatefulShellRoute(
        navigatorContainerBuilder: shellBranchContainer,
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                name: Routes.homeName,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                name: Routes.settingsName,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // Pushed over the shell — the `_template` example slice.
      GoRoute(
        path: Routes.example,
        name: Routes.exampleName,
        builder: (context, state) => const ExampleScreen(),
      ),
    ],
  );
});
