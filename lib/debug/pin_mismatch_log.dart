import 'dart:collection';

import 'package:flutter/foundation.dart';

@immutable
class PinMismatchEntry {
  const PinMismatchEntry({
    required this.host,
    required this.receivedPin,
    required this.at,
  });

  final String host;

  /// The SPKI hash the server presented (public, not a secret).
  final String receivedPin;
  final DateTime at;
}

/// The last certificate-pin mismatches, for the debug drawer. Fed by the
/// bootstrap `onMismatch` callback in dev and staging only.
class PinMismatchLog extends ChangeNotifier {
  PinMismatchLog({this.capacity = 10, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final int capacity;
  final DateTime Function() _now;
  final ListQueue<PinMismatchEntry> _entries = ListQueue();

  /// Newest first.
  List<PinMismatchEntry> get entries =>
      List.unmodifiable(_entries.toList().reversed);

  void record({required String host, required String receivedPin}) {
    _entries.addLast(
      PinMismatchEntry(host: host, receivedPin: receivedPin, at: _now()),
    );
    while (_entries.length > capacity) {
      _entries.removeFirst();
    }
    notifyListeners();
  }
}
