import 'package:flutter/services.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';

/// How the app hides its content in the app switcher
/// (docs/security.md#privacy-screen).
enum PrivacyScreenMode {
  /// `ENABLE_PRIVACY_SCREEN` is off.
  off,

  /// The platform hides the snapshot: Android 13+ and iOS.
  native,

  /// `PrivacyOverlay` covers the app while it is not resumed: Android 24-32,
  /// or when the native call failed. Best effort.
  overlay,
}

/// Asks the platform to hide the app-switcher snapshot. Called once at
/// startup by `enablePrivacyScreen`, and only while the flag is on.
class PrivacyScreen {
  PrivacyScreen({MethodChannel? channel, AppLogger? logger})
    : _channel = channel ?? const MethodChannel(channelName),
      _logger = logger;

  static const channelName = 'flutter_bedrock/privacy_screen';

  final MethodChannel _channel;
  final AppLogger? _logger;

  Future<PrivacyScreenMode> enable() async {
    try {
      final native = await _channel.invokeMethod<bool>('enable') ?? false;
      return native ? PrivacyScreenMode.native : PrivacyScreenMode.overlay;
    } on MissingPluginException {
      _logger?.warning(
        'Privacy screen: no native handler; using the Flutter overlay',
      );
    } on PlatformException catch (e) {
      _logger?.warning(
        'Privacy screen: native enable failed (${e.code}); '
        'using the Flutter overlay',
      );
    }
    return PrivacyScreenMode.overlay;
  }
}
