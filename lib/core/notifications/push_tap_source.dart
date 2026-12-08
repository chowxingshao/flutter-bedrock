import 'dart:async';

/// A notification the user tapped, carrying the message `data` payload so the
/// app can open its `deepLink` (docs/deep-links.md#notification-taps).
class PushTap {
  const PushTap(this.data);
  final Map<String, dynamic> data;
}

/// Where the app gets notification taps from. [PushNotificationService]
/// implements it; tests use a fake with no Firebase.
abstract interface class PushTapSource {
  /// Starts push: permission prompt, handlers, and the cold-start tap.
  Future<void> init();

  /// The tap that arrived while nothing listened (a cold start), once.
  PushTap? takePendingTap();

  /// Taps from now on.
  Stream<PushTap> get onNotificationTap;
}

/// Taps for the app to route: delivered while someone listens, otherwise
/// kept (latest wins) until [takePending]. A broadcast stream alone would
/// drop the cold-start tap fired during `init()` before the app listens.
class PendingTapStream {
  final StreamController<PushTap> _controller =
      StreamController<PushTap>.broadcast();
  PushTap? _pending;

  Stream<PushTap> get stream => _controller.stream;

  void add(PushTap tap) {
    if (_controller.hasListener) {
      _controller.add(tap);
    } else {
      _pending = tap;
    }
  }

  PushTap? takePending() {
    final tap = _pending;
    _pending = null;
    return tap;
  }
}
