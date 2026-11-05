import 'dart:async';
import 'dart:ui';

import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/observers/app_provider_observer.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single, flavor-parameterised entry point used by every `main_*.dart`.
///
/// Responsibilities, in order:
/// 1. Run everything inside a guarded zone so *no* async error goes unlogged.
/// 2. Load the flavor's `.env`, then build the DI graph.
/// 3. Install global Flutter/platform error handlers (no raw red screens).
/// 4. Restore any persisted session before the first frame.
/// 5. Run the app with the Riverpod observer attached.
Future<void> bootstrap(Flavor flavor) async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // House-timed defaults for every flutter_animate effect chain (the
      // reveal-motion engine — see AppMotion / AppReveal). Individual effects
      // may still override duration/curve, but the convention is not to.
      Animate.defaultDuration = AppDuration.moderate;
      Animate.defaultCurve = AppCurve.enter;

      // Draw behind the status/navigation bars; their tint follows the app
      // theme via the AnnotatedRegion in `app.dart`.
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

      // Push is opt-in and guarded: this template ships no committed
      // `google-services.json` / `GoogleService-Info.plist`, so
      // `Firebase.initializeApp()` would throw without one. The app must run
      // fine either way — add your own Firebase config to enable push.
      try {
        await Firebase.initializeApp();
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
      } on Object catch (e) {
        debugPrint('Push disabled (no Firebase config): $e');
      }

      final env = await Env.load(flavor);
      await configureDependencies(env);

      // Mirror the API base URL into plain prefs so the FCM background isolate
      // — which never loads `Env` — can run a tray notification action offline
      // of the DI graph. See `notification_action_executor.dart`.
      await (await SharedPreferences.getInstance()).setString(
        PrefKeys.apiBaseUrl,
        env.apiBaseUrl,
      );

      final logger = getIt<AppLogger>();

      // Framework errors (build/layout/paint) -> logger instead of red screen.
      FlutterError.onError = (details) {
        logger.handle(details.exception, details.stack, 'FlutterError');
      };
      // Errors escaping the framework (e.g. in platform callbacks).
      PlatformDispatcher.instance.onError = (error, stack) {
        logger.handle(error, stack, 'PlatformDispatcher');
        return true;
      };

      await getIt<SessionManager>().restore();

      runApp(
        ProviderScope(
          observers: [buildProviderObserver(logger)],
          child: const App(),
        ),
      );
    },
    (error, stack) {
      // Last line of defence for uncaught async errors.
      if (getIt.isRegistered<AppLogger>()) {
        getIt<AppLogger>().handle(error, stack, 'Uncaught zone error');
      } else {
        // Logger not yet built (error during very early init).
        debugPrint('Fatal bootstrap error: $error\n$stack');
      }
    },
  );
}
