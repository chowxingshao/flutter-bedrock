/// Where remote-config values come from (Firebase Remote Config, your own
/// endpoint, ...). Return yours from `buildRemoteConfigSource` in
/// `lib/app/composition/product_services.dart`.
///
/// [fetch] returns every current value by key; values that are not
/// `String`, `num` or `bool` are ignored. Throw on failure: the cached
/// values stay in use.
// ignore: one_member_abstracts
abstract interface class RemoteConfigSource {
  Future<Map<String, Object?>> fetch();
}
