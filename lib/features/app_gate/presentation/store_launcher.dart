import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a store link in the store app or browser; replaced in tests.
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
