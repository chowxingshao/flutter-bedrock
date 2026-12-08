import 'dart:io';

import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';

enum PinningStatus {
  /// `ENABLE_CERT_PINNING` is off.
  off,

  /// `PinningHttpOverrides` is `HttpOverrides.global`.
  enforced,

  /// `CERT_PINS_EXPIRE` has passed; nothing was installed.
  expired,
}

/// Makes every dart:io `HttpClient` check `CERT_PINS`
/// (docs/security.md#certificate-pinning). Call before
/// `configureDependencies`, so every client the app builds is pinned. Off or
/// expired: `HttpOverrides.global` is not touched.
PinningStatus installCertificatePinning(
  Env env, {
  DateTime Function() clock = DateTime.now,
  void Function(CertificatePinMismatch mismatch)? onMismatch,
}) {
  final pins = env.certPins;
  if (!env.capabilities.certPinning || pins == null) return PinningStatus.off;
  if (pins.isExpired(clock())) return PinningStatus.expired;
  HttpOverrides.global = PinningHttpOverrides(pins, onMismatch: onMismatch);
  return PinningStatus.enforced;
}

/// Asks the platform to hide the app-switcher snapshot when
/// `ENABLE_PRIVACY_SCREEN` is on (docs/security.md#privacy-screen). Off: the
/// platform is never asked and the mode is `off`.
Future<PrivacyScreenMode> enablePrivacyScreen(
  Env env, {
  AppLogger? logger,
  PrivacyScreen? screen,
}) async {
  if (!env.capabilities.privacyScreen) return PrivacyScreenMode.off;
  return (screen ?? PrivacyScreen(logger: logger)).enable();
}
