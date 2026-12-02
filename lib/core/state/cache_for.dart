import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps an auto-dispose provider alive for [duration] after its last
/// listener leaves, so going Back to a recent screen or query does not
/// reload it. Call it from `build`.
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
