import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// The kind of biometric the device offers, for choosing the right UI glyph.
/// [face] covers Face ID / face unlock; [fingerprint] covers touch sensors (and
/// is the fallback when the platform only reports a generic strong/weak class).
enum BiometricKind { face, fingerprint }

/// Thin wrapper over [LocalAuthentication] for fingerprint / Face ID checks.
///
/// Swallows the platform exceptions `local_auth` throws (no hardware, not
/// enrolled, locked out, user cancelled) and reports them as a plain `false`,
/// so callers can treat "biometrics unavailable" and "authentication failed"
/// uniformly without try/catch.
class BiometricService {
  BiometricService([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// Whether the device has biometric hardware that is enrolled and usable.
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  /// The enrolled biometric kind, for picking the matching UI glyph — [face]
  /// when face unlock is available, otherwise [fingerprint] (also the fallback
  /// when the platform only reports a generic strong/weak class). Null when no
  /// biometric is enrolled.
  Future<BiometricKind?> availableKind() async {
    try {
      final enrolled = await _auth.getAvailableBiometrics();
      if (enrolled.contains(BiometricType.face)) return BiometricKind.face;
      if (enrolled.isEmpty) return null;
      return BiometricKind.fingerprint;
    } on PlatformException {
      return null;
    }
  }

  /// Prompts for a biometric scan. Returns `true` only on a successful scan;
  /// any failure or cancellation returns `false`.
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
