import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps an auto-dispose provider alive for [duration] after its last
/// listener leaves, so going Back to a recent screen or query does not
/// reload it. Call it from `build`.
///
/// The timer starts when the last listener leaves (`onCancel`). A provider
/// that is only `read`, never watched or listened to, never gets that
/// callback, so it stays alive until its container is disposed.
void cacheFor(Ref ref, Duration duration) {
  final link = ref.keepAlive();
  Timer? timer;
  ref
    ..onCancel(() {
      timer?.cancel();
      timer = Timer(duration, link.close);
    })
    ..onResume(() => timer?.cancel())
    ..onDispose(() => timer?.cancel());
}
