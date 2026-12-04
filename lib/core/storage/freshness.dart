/// How usable a cached value is.
enum Freshness {
  /// Show it; no request needed.
  fresh,

  /// Show it, and fetch a newer one in the background.
  stale,

  /// Too old to show; load from the network.
  expired,
}

/// Turns the time a value was cached into a [Freshness]
/// (docs/local-persistence.md).
class FreshnessPolicy {
  FreshnessPolicy({
    required this.maxAge,
    required this.maxStale,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Younger than this is [Freshness.fresh].
  final Duration maxAge;

  /// Younger than this (and at least [maxAge]) is [Freshness.stale];
  /// anything older is [Freshness.expired].
  final Duration maxStale;

  final DateTime Function() _now;

  Freshness of(DateTime cachedAt) {
    final age = _now().difference(cachedAt);
    if (age < maxAge) return Freshness.fresh;
    if (age < maxStale) return Freshness.stale;
    return Freshness.expired;
  }
}
