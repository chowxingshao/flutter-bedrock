import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a store link in the store app or browser; replaced in tests. Used
/// by the app gates' Update buttons and Settings' "Rate this app".
final storeLauncherProvider = Provider<Future<void> Function(Uri)>((ref) {
  final logger = ref.watch(loggerProvider);
  return (uri) async {
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      // Never the URL itself.
      if (!opened) logger.warning('No app could open the store link');
    } on Object catch (error) {
      logger.warning(
        'Could not open the store link',
        context: {'error': error.runtimeType.toString()},
      );
    }
  };
});

/// `STORE_URL_IOS` on iOS, `STORE_URL_ANDROID` otherwise; `null` when unset.
Uri? storeUrlFor(Env env, TargetPlatform platform) =>
    platform == TargetPlatform.iOS ? env.storeUrlIos : env.storeUrlAndroid;

/// This platform's store link from `Env`; `null` when `Env` is not loaded
/// (tests, catalog) or the link is unset.
final appStoreUrlProvider = Provider<Uri?>((ref) {
  final env = Env.maybeInstance;
  return env == null ? null : storeUrlFor(env, defaultTargetPlatform);
});
