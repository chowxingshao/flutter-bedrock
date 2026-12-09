import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/composition/auth_composition.dart';
import 'package:flutter_bedrock/app/composition/crash_reporting.dart';
import 'package:flutter_bedrock/app/composition/database_composition.dart';
import 'package:flutter_bedrock/app/composition/debug_composition.dart';
import 'package:flutter_bedrock/app/composition/product_services.dart';
import 'package:flutter_bedrock/app/composition/security_composition.dart';
import 'package:flutter_bedrock/app/observers/app_provider_observer.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/api_mode_override.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single, flavor-parameterised entry point used by every `main_*.dart`.
///
/// Responsibilities, in order:
/// 1. Run everything inside a guarded zone so *no* async error goes unlogged.
/// 2. Load the flavor's `.env`, then build the DI graph.
/// 2a. Install certificate pinning first when ENABLE_CERT_PINNING is on
///    (docs/security.md).
/// 2b. Dev/staging: apply the debug drawer's API-mode override; register its
///    recorders.
/// 3. Register crash-report transports (only when ENABLE_CRASH_REPORTING is
///    on). This happens *before* the global handlers below are installed, so
///    any handlers an SDK installs during its setup are replaced and every
///    error still goes through the redacting logger.
/// 3b. Register the opt-in product services (only those whose flag is on).
/// 4. Install global Flutter/platform error handlers (no raw red screens),
///    then `installErrorWidgetBuilder` for a calm build-error view.
/// 5. Compose the database (when enabled) and auth (register the session
///    refresher), then restore any persisted session before the first frame.
/// 5b. Ask the platform for the privacy screen when ENABLE_PRIVACY_SCREEN is on.
/// 6. Run the app with the Riverpod observers attached.
Future<void> bootstrap(Flavor flavor) async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // House-timed defaults for every flutter_animate effect chain (the
      // reveal-motion engine - see AppMotion / AppReveal). Individual effects
      // may still override duration/curve, but the convention is not to.
      Animate.defaultDuration = AppDuration.moderate;
      Animate.defaultCurve = AppCurve.enter;

      // Draw behind the status/navigation bars; their tint follows the app
      // theme via the AnnotatedRegion in `app.dart`.
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

      // Dev/staging: the debug drawer's API-mode override applies here
      // (docs/debug-drawer.md#api-mode). Compiled out of prod.
      String? discardedOverride;
      final Env env;
      if (debugToolsAvailable && !flavor.isProd) {
        final loaded = await loadEnvForDebugBuild(
          flavor,
          prefs: await SharedPreferences.getInstance(),
          readFile: () async {
            await dotenv.load(fileName: flavor.envFileName);
            return Map.of(dotenv.env);
          },
          load: (overrides) => Env.load(flavor, overrides: overrides),
        );
        env = loaded.env;
        discardedOverride = loaded.discarded;
      } else {
        env = await Env.load(flavor);
      }
      // Certificate pinning (docs/security.md): before any HTTP client is
      // built, so Dio, the reachability probe and NetworkImage are pinned.
      final pinning = installCertificatePinning(
        env,
        onMismatch: (mismatch) {
          if (!getIt.isRegistered<AppLogger>()) return;
          getIt<AppLogger>().error(
            'Certificate pin mismatch',
            error: mismatch,
            context: {
              'host': mismatch.host,
              'receivedPin': mismatch.receivedPin,
            },
          );
          if (debugToolsAvailable && getIt.isRegistered<PinMismatchLog>()) {
            getIt<PinMismatchLog>().record(
              host: mismatch.host,
              receivedPin: mismatch.receivedPin ?? 'no readable certificate',
            );
          }
        },
      );
      if (env.capabilities.push) {
        await Firebase.initializeApp();
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
      }
      final mockBackend = env.apiMode == ApiMode.mock
          ? MockBackend(requireAuth: env.capabilities.auth)
          : null;
      final mockAdapter = mockBackend == null
          ? null
          : MockDioAdapter(mockBackend);
      await configureDependencies(env, adapter: mockAdapter);
      if (mockBackend != null) getIt.registerSingleton(mockBackend);
      if (mockAdapter != null) getIt.registerSingleton(mockAdapter);

      final logger = getIt<AppLogger>();
      if (discardedOverride != null) {
        logger.warning(
          'Debug API-mode override discarded; using the env file',
          context: {'reason': discardedOverride},
        );
      }
      if (debugToolsAvailable) registerDebugTools(env);
      if (pinning == PinningStatus.expired) {
        logger.warning(
          'CERT_PINS_EXPIRE has passed: certificate pinning is not enforced',
          context: {'expiresOn': env.certPins?.expiresOn?.toIso8601String()},
        );
      }
      // Crash-reporting transports. The factory runs only when
      // ENABLE_CRASH_REPORTING is on, so a disabled SDK never initialises.
      await registerCrashTransports(logger, env);

      // Analytics, remote config and in-app review (docs/product-services.md).
      // Each factory runs only when its flag is on.
      await registerProductServices(
        env: env,
        logger: logger,
        store: getIt<KeyValueStore>(),
        api: getIt<BaseApi>(),
      );

      // Framework errors (build/layout/paint) -> logger instead of red screen.
      FlutterError.onError = (details) {
        logger.handle(
          details.exception,
          details.stack,
          message: 'FlutterError',
        );
      };
      // Errors escaping the framework (e.g. in platform callbacks).
      PlatformDispatcher.instance.onError = (error, stack) {
        logger.handle(error, stack, message: 'PlatformDispatcher');
        return true;
      };

      // Release/profile: a calm, localized view instead of the grey box.
      // Debug keeps Flutter's detailed red screen.
      installErrorWidgetBuilder(verbose: kDebugMode);

      // Before composeAuth: a restore that expires the session must already
      // find the wipe hook registered.
      await composeDatabase(
        enabled: env.capabilities.database,
        authEnabled: env.capabilities.auth,
        session: getIt<SessionManager>(),
        store: getIt<KeyValueStore>(),
        logger: logger,
      );
      final auth = await composeAuth(
        authEnabled: env.capabilities.auth,
        restoreSession: env.apiMode == ApiMode.mock,
        api: getIt<BaseApi>(),
        session: getIt<SessionManager>(),
        bridge: getIt<SessionRefreshBridge>(),
      );

      // Privacy screen (docs/security.md): asks the platform once; off means
      // no channel call.
      final privacyMode = await enablePrivacyScreen(env, logger: logger);
      runApp(
        ProviderScope(
          overrides: [
            privacyScreenModeProvider.overrideWithValue(privacyMode),
            if (auth != null) authRepositoryProvider.overrideWithValue(auth),
          ],
          observers: [
            buildProviderObserver(logger),
            AppProviderFailureObserver(logger),
          ],
          child: const App(),
        ),
      );
    },
    (error, stack) {
      // Last line of defence for uncaught async errors.
      if (getIt.isRegistered<AppLogger>()) {
        getIt<AppLogger>().handle(error, stack, message: 'Uncaught zone error');
      } else {
        // Logger not yet built (error during very early init).
        debugPrint('Fatal bootstrap error: $error\n$stack');
      }
    },
  );
}
