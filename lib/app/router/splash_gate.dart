import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks whether the startup splash animation has finished playing once.
///
/// The router holds on [Routes.splash] until this flips to `true`, so the intro
/// logo animation always plays through before the first auth-driven redirect
/// (session restore usually resolves in milliseconds, which would otherwise
/// skip straight past the splash). Wired into GoRouter's `refreshListenable`
/// so completing it re-runs the redirect logic.
class SplashGate extends ChangeNotifier {
  bool _isComplete = false;
  bool get isComplete => _isComplete;

  /// Called by the splash screen when the intro animation finishes. Idempotent.
  void markComplete() {
    if (_isComplete) return;
    _isComplete = true;
    notifyListeners();
  }
}

/// App-lifetime [SplashGate]. Read by the router (as part of its listenable)
/// and by the splash screen (to mark completion).
final splashGateProvider = Provider<SplashGate>((ref) {
  final gate = SplashGate();
  ref.onDispose(gate.dispose);
  return gate;
});
