import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:go_router/go_router.dart';

/// Central redirect logic, driven by [SessionManager.status].
///
/// GoRouter re-runs this whenever the session notifies (it's wired as
/// `refreshListenable`), so navigation reacts automatically to
/// login / logout.
String? guardRedirect(
  SessionManager session,
  GoRouterState state, {
  required bool onboardingComplete,
  required bool splashComplete,
}) {
  final location = state.matchedLocation;

  // Hold on the splash while its intro animation is still playing, so it plays
  // through once even when the session resolves near-instantly.
  if (location == Routes.splash && !splashComplete) return null;

  switch (session.status) {
    case AuthStatus.unknown:
      // Still restoring the session — hold on the splash screen.
      return location == Routes.splash ? null : Routes.splash;

    case AuthStatus.unauthenticated:
      // Unauthenticated users land on login.
      if (location == Routes.splash) return Routes.login;
      // Allow any auth-flow screen; bounce everything else to login.
      return Routes.publicRoutes.contains(location) ? null : Routes.login;

    case AuthStatus.authenticated:
      // Resolved + signed in: bounce away from splash/auth screens.
      const guarded = {Routes.splash, ...Routes.publicRoutes};
      return guarded.contains(location) ? Routes.home : null;
  }
}
