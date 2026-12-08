import 'dart:async';
import 'dart:convert';

import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';

/// The last-known policy and the dismissed recommended version, so the gate
/// can decide before the network answers and while it cannot.
class VersionPolicyStore {
  VersionPolicyStore(this._store);

  final KeyValueStore _store;

  /// The stored policy; a corrupt entry is removed and reads as null.
  VersionPolicy? readPolicy() {
    final raw = _store.getString(PrefKeys.appGatePolicy);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic>) return VersionPolicy.fromJson(json);
    } on FormatException {
      // Falls through: the entry is unusable.
    }
    unawaited(_store.remove(PrefKeys.appGatePolicy));
    return null;
  }

  Future<void> writePolicy(VersionPolicy policy) =>
      _store.setString(PrefKeys.appGatePolicy, jsonEncode(policy.toJson()));

  AppVersion? readDismissed() =>
      AppVersion.tryParse(_store.getString(PrefKeys.appGateDismissed));

  Future<void> writeDismissed(AppVersion version) =>
      _store.setString(PrefKeys.appGateDismissed, '$version');
}
