/// Typed state in a route's query string (docs/state-and-navigation.md).
///
/// [encode] leaves out values equal to the default, so the default query is
/// the bare path. [decode] falls back to the default for a missing or
/// invalid value, so a hand-edited or stale link never breaks the screen.
abstract interface class UrlQueryCodec<Q> {
  Q decode(Map<String, String> params);

  Map<String, String> encode(Q query);
}

/// [path] with [params] as its query string; the bare path when empty.
String locationWith(String path, Map<String, String> params) =>
    params.isEmpty ? path : Uri(path: path, queryParameters: params).toString();
