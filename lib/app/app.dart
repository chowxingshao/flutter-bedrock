import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/router/push_tap_router.dart';
import 'package:flutter_bedrock/app/router/screen_view_tracker.dart';
import 'package:flutter_bedrock/core/analytics/analytics_user_binding.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_overlay.dart';
import 'package:flutter_bedrock/debug/debug_drawer_host.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/reset_demo.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/auth/data/auth_user_loader.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_skeletonizer_scope.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/loading_overlay.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Root widget. Wires together theming, localization, routing, and the global
/// loading overlay. Kept deliberately thin â€” all wiring lives in providers.
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final AppLifecycleListener _lifecycle;
  PushTapRouter? _pushTaps;
  ScreenViewTracker? _screenViews;
  AnalyticsUserBinding? _analyticsUser;

  @override
  void initState() {
    super.initState();
    // On resume, re-hydrate the session from secure storage: something
    // outside the widget tree (e.g. a background isolate handling a
    // notification action) may have changed it since the app paused.
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(reachabilityProvider)?.pause(),
      onResume: () {
        ref.read(reachabilityProvider)?.resume();
        if (Env.maybeInstance?.capabilities.auth ?? false) {
          unawaited(ref.read(sessionManagerProvider).reload());
        }
        if (ref.read(appGatesEnabledProvider)) {
          unawaited(ref.read(appGateProvider.notifier).onResume());
        }
        unawaited(ref.read(remoteConfigProvider).onResume());
      },
    );
    // Push starts after the first frame, so its permission prompt shows over
    // the first screen and the router is listening before init() fires the
    // cold-start tap (docs/optional-capabilities.md). Move this call if a
    // project wants an explanation screen before the prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startPush();
      _startProductServices();
    });
  }

  void _startPush() {
    if (!mounted) return;
    final source = ref.read(pushTapSourceProvider);
    if (source == null) return;
    final logger = ref.read(loggerProvider);
    _pushTaps = PushTapRouter(
      source: source,
      router: ref.read(goRouterProvider),
      logger: logger,
    )..start();
    unawaited(_initPush(source, logger));
  }

  Future<void> _initPush(PushTapSource source, AppLogger logger) async {
    try {
      await source.init();
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'Push notifications failed to start',
      );
    }
  }

  /// Analytics and remote config start after the first frame, like push, so
  /// the router has its first location and startup never waits on a fetch.
  /// Off services (the disabled implementations) start nothing.
  void _startProductServices() {
    if (!mounted) return;
    final analytics = ref.read(analyticsProvider);
    if (analytics.isEnabled) {
      _screenViews = ScreenViewTracker(
        router: ref.read(goRouterProvider),
        analytics: analytics,
      )..start();
      if (ref.read(authEnabledProvider)) {
        _analyticsUser = AnalyticsUserBinding(
          session: ref.read(sessionManagerProvider),
          analytics: analytics,
        )..start();
      }
    }
    final config = ref.read(remoteConfigProvider);
    if (config.isEnabled) unawaited(config.start());
  }

  @override
  void dispose() {
    _screenViews?.dispose();
    _analyticsUser?.dispose();
    _pushTaps?.dispose();
    _lifecycle.dispose();
    super.dispose();
  }

  /// Dev/staging only (docs/debug-drawer.md): the bug button and drawer over
  /// [child], gate screens included. `debugToolsAvailable` is a compile-time
  /// constant, so prod builds contain no drawer at all; the loaded, non-prod
  /// Env is the runtime second guard.
  Widget _withDebugTools(Widget child, GoRouter router, Env? env) {
    if (debugToolsAvailable && env != null && !env.flavor.isProd) {
      return DebugDrawerHost(
        backButtonDispatcher: router.backButtonDispatcher,
        child: child,
      );
    }
    return child;
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(authEnabledProvider)) ref.watch(authUserLoaderProvider);
    final router = ref.watch(goRouterProvider);
    final backend = ref.watch(mockBackendProvider);
    final resetDemoAction = backend == null ? null : () => resetDemo(ref);
    final locale = ref.watch(localeControllerProvider);
    final mode = ref.watch(themeModeControllerProvider);
    final env = ref.watch(envProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrightness(Brightness.light),
      darkTheme: AppTheme.forBrightness(Brightness.dark),
      themeMode: mode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: router,
      // Make the transparent status/nav bars follow the active theme: dark
      // icons on a light background, light icons on a dark background.
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final iconBrightness = isDark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: iconBrightness,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: iconBrightness,
          ),
          child: PrivacyOverlay(
            // read: the mode is fixed at startup.
            mode: ref.read(privacyScreenModeProvider),
            child: _withDebugTools(
              Consumer(
                builder: (context, ref, child) => OnlineStatusScope(
                  isOnline: ref.watch(onlineStatusProvider).value ?? true,
                  child: child!,
                ),
                child: AppGate(
                  navigatorKey: router.routerDelegate.navigatorKey,
                  backButtonDispatcher: router.backButtonDispatcher,
                  onResetDemo: resetDemoAction,
                  child: LoadingOverlay(
                    child: AppSkeletonizerScope(
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              router,
              env,
            ),
          ),
        );
      },
    );
  }
}
