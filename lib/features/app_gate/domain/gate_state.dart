import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';

/// Store links the Update button may open; anything else is dropped.
const allowedStoreSchemes = {'https', 'market', 'itms-apps'};

/// What the app gate shows.
@immutable
sealed class GateState {
  const GateState();

  /// Force update and maintenance cover the whole app.
  bool get blocking => false;
}

final class GateOpen extends GateState {
  const GateOpen();

  @override
  bool operator ==(Object other) => other is GateOpen;

  @override
  int get hashCode => (GateOpen).hashCode;
}

final class GateUpdateAvailable extends GateState {
  const GateUpdateAvailable(this.recommended, this.storeUrl);

  final AppVersion recommended;
  final Uri? storeUrl;

  @override
  bool operator ==(Object other) =>
      other is GateUpdateAvailable &&
      other.recommended == recommended &&
      other.storeUrl == storeUrl;

  @override
  int get hashCode => Object.hash(recommended, storeUrl);
}

final class GateForceUpdate extends GateState {
  const GateForceUpdate(this.storeUrl);

  final Uri? storeUrl;

  @override
  bool get blocking => true;

  @override
  bool operator ==(Object other) =>
      other is GateForceUpdate && other.storeUrl == storeUrl;

  @override
  int get hashCode => storeUrl.hashCode;
}

final class GateMaintenance extends GateState {
  const GateMaintenance();

  @override
  bool get blocking => true;

  @override
  bool operator ==(Object other) => other is GateMaintenance;

  @override
  int get hashCode => (GateMaintenance).hashCode;
}

/// Decides the gate, in order: no policy → open; maintenance; unknown
/// installed version → open; below minimum → force update; below recommended
/// (and not dismissed) → update available; otherwise open.
GateState evaluateGate({
  VersionPolicy? policy,
  AppVersion? installed,
  AppVersion? dismissedRecommended,
  Uri? fallbackStoreUrl,
}) {
  if (policy == null) return const GateOpen();
  if (policy.maintenance) return const GateMaintenance();
  if (installed == null) return const GateOpen();
  final storeUrl = _allowed(policy.storeUrl) ?? _allowed(fallbackStoreUrl);
  if (installed < policy.minimum) return GateForceUpdate(storeUrl);
  final recommended = policy.recommended < policy.minimum
      ? policy.minimum
      : policy.recommended;
  if (installed < recommended && dismissedRecommended != recommended) {
    return GateUpdateAvailable(recommended, storeUrl);
  }
  return const GateOpen();
}

Uri? _allowed(Uri? url) =>
    url != null && allowedStoreSchemes.contains(url.scheme.toLowerCase())
    ? url
    : null;
