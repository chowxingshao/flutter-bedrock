import 'dart:async';

import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/color_scheme_controller.dart';
import 'package:flutter_bedrock/shared/theme/font_controller.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_skeletonizer_scope.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/loading_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root widget. Wires together theming, localization, routing, and the global
/// loading overlay. Kept deliberately thin — all wiring lives in providers.
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // On resume, re-hydrate the session from secure storage: something
    // outside the widget tree (e.g. a background isolate handling a
    // notification action) may have changed it since the app paused.
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(ref.read(sessionManagerProvider).reload()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final locale = ref.watch(localeControllerProvider);
    final colorScheme = ref.watch(colorSchemeControllerProvider);
    final font = ref.watch(fontControllerProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      // No `darkTheme`/`themeMode`: each selectable world already carries its
      // own brightness (see AppColorScheme), so there's nothing for the OS
      // light/dark setting to drive.
      theme: AppTheme.of(colorScheme, font.googleName),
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
          // Ignore the OS text-size setting so layouts stay consistent across
          // devices; the app has its own in-app type scale instead.
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.noScaling),
            child: LoadingOverlay(
              child: AppSkeletonizerScope(
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
    );
  }
}
