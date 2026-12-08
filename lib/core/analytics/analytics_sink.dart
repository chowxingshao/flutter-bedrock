/// A destination for analytics (Firebase Analytics, your own endpoint, ...).
///
/// Return yours from `buildAnalyticsSinks` in
/// `lib/app/composition/product_services.dart`. Events reach a sink already
/// validated and scrubbed, and only while the user has consented. A sink may
/// throw: the service logs the first failure and keeps going.
abstract interface class AnalyticsSink {
  Future<void> logEvent(String name, Map<String, Object> params);

  /// [screenName] is a route pattern such as `/items/:id`.
  Future<void> logScreenView(String screenName);

  /// An opaque backend id, or `null` after sign-out. Never an email or name.
  Future<void> setUserId(String? id);

  /// Mirrors the user's consent; sent once at startup with the starting
  /// state, then on every change.
  Future<void> setCollectionEnabled({required bool enabled});
}
