import 'dart:async';
import 'dart:convert';

import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers each fetch with [next], or throws [error] when set.
class FakeConfigSource implements RemoteConfigSource {
  Map<String, Object?> next = const {};
  Error? error;
  int calls = 0;

  @override
  Future<Map<String, Object?>> fetch() async {
    calls++;
    final failure = error;
    if (failure != null) throw failure;
    return next;
  }
}

/// Never answers.
class HangingConfigSource implements RemoteConfigSource {
  @override
  Future<Map<String, Object?>> fetch() =>
      Completer<Map<String, Object?>>().future;
}

/// Each fetch waits until the test completes it by index.
class QueuedConfigSource implements RemoteConfigSource {
  final completers = <Completer<Map<String, Object?>>>[];

  @override
  Future<Map<String, Object?>> fetch() {
    final completer = Completer<Map<String, Object?>>();
    completers.add(completer);
    return completer.future;
  }

  void complete(int index, Map<String, Object?> values) =>
      completers[index].complete(values);
}

/// A fresh store, optionally holding [cached] as the last fetched values.
Future<KeyValueStore> storeWithConfig([Map<String, Object>? cached]) async {
  SharedPreferences.setMockInitialValues({
    if (cached != null) PrefKeys.remoteConfigValues: jsonEncode(cached),
  });
  return KeyValueStore.create();
}
