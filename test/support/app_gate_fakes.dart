import 'dart:async';

import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'fakes.dart';

/// A policy from version strings (`policy(min: '2.0.0')`).
VersionPolicy policy({
  String min = '0.0.0',
  String rec = '0.0.0',
  bool maintenance = false,
  String? store,
}) => VersionPolicy(
  minimum: AppVersion.tryParse(min)!,
  recommended: AppVersion.tryParse(rec)!,
  maintenance: maintenance,
  storeUrl: store == null ? null : Uri.parse(store),
);

/// Answers every fetch with [result] (change it between fetches).
class FakePolicyRepository implements VersionPolicyRepository {
  FakePolicyRepository(this.result);

  Result<VersionPolicy> result;
  int calls = 0;

  @override
  FutureResult<VersionPolicy> fetch() async {
    calls++;
    return result;
  }
}

/// Each fetch waits until the test completes its entry in [pending].
class ScriptedPolicyRepository implements VersionPolicyRepository {
  final pending = <Completer<Result<VersionPolicy>>>[];

  @override
  FutureResult<VersionPolicy> fetch() {
    final completer = Completer<Result<VersionPolicy>>();
    pending.add(completer);
    return completer.future;
  }
}

/// Turns app gates on with [repository] and an installed [version].
List<Override> gateOverrides({
  required VersionPolicyRepository repository,
  String version = '1.0.0',
  Uri? fallbackStoreUrl,
  DateTime Function()? clock,
}) => [
  // loggerProvider reads GetIt, which tests do not set up.
  loggerProvider.overrideWithValue(fakeLogger),
  appGatesEnabledProvider.overrideWithValue(true),
  appInfoProvider.overrideWithValue(
    AppInfo(version: version, buildNumber: '1'),
  ),
  versionPolicyRepositoryProvider.overrideWithValue(repository),
  fallbackStoreUrlProvider.overrideWithValue(fallbackStoreUrl),
  if (clock != null) appGateClockProvider.overrideWithValue(clock),
];
