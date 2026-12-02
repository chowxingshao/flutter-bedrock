/// Removes secrets from anything about to be logged.
///
/// Used by `AppLogger` before a message, context map or error reaches Talker
/// or a `LogTransport`. Two strategies, because Dart log payloads are mostly
/// strings:
///
/// * **Keys** — in maps, a value under a sensitive key becomes [redacted].
///   A key is sensitive when, lower-cased with every non-alphanumeric
///   character removed, it *contains* a needle (`api_key`, `X-Api-Key` and
///   `apiKey` all match `apikey`).
/// * **Text** — `Bearer`/`Basic` credentials, JWT-shaped strings, cookie
///   headers, and `key=value` / `key: value` / `"key": "value"` pairs with a
///   sensitive key are replaced inside any string.
///
/// Nothing here throws: input that cannot be processed becomes
/// [unredactable].
class Redactor {
  const Redactor({this.extraKeys = const []});

  /// Needles every redactor checks, already normalised.
  static const List<String> defaultKeys = [
    'password',
    'token',
    'authorization',
    'cookie',
    'secret',
    'apikey',
  ];

  static const String redacted = '[REDACTED]';
  static const String unredactable = '[unredactable]';
  static const int maxDepth = 8;
  static const int maxItems = 1000;
  static const int maxTextLength = 100000;

  /// Additional needles (normalised the same way as keys).
  final List<String> extraKeys;

  static final RegExp _nonAlphanumeric = RegExp('[^a-z0-9]');
  static final RegExp _authScheme = RegExp(
    r'\b(Bearer|Basic)\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );
  static final RegExp _jwt = RegExp(
    r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*',
  );
  static final RegExp _cookieHeader = RegExp(
    r'\b(set-cookie|cookie)\s*:[^\n]*',
    caseSensitive: false,
  );
  static final RegExp _jsonPair = RegExp(
    r'"([^"\\]{1,64})"(\s*:\s*)"((?:[^"\\]|\\.)*)"',
  );
  static final RegExp _pairKey = RegExp(r'([A-Za-z0-9_\-]{1,64})(\s*[=:]\s*)');
  static final RegExp _pairValue = RegExp(
    r'''"[^"]*"|'[^']*'|[^\s&,;"'})\[\]]+''',
  );

  static String _normalise(String key) =>
      key.toLowerCase().replaceAll(_nonAlphanumeric, '');

  bool isSensitiveKey(String key) {
    final normalised = _normalise(key);
    if (normalised.isEmpty) return false;
    for (final needle in [...defaultKeys, ...extraKeys.map(_normalise)]) {
      if (needle.isNotEmpty && normalised.contains(needle)) return true;
    }
    return false;
  }

  String redactText(String text) {
    try {
      var out = text.length > maxTextLength
          ? '${text.substring(0, maxTextLength)}…[truncated]'
          : text;
      out = out
          .replaceAllMapped(_cookieHeader, (m) => '${m[1]}: $redacted')
          .replaceAllMapped(_authScheme, (m) => '${m[1]} $redacted')
          .replaceAll(_jwt, redacted)
          .replaceAllMapped(
            _jsonPair,
            (m) =>
                isSensitiveKey(m[1]!) ? '"${m[1]}"${m[2]}"$redacted"' : m[0]!,
          );
      return _redactPairs(out);
    } on Object {
      return unredactable;
    }
  }

  /// Replaces the value of every `key=value` / `key: value` pair whose key is
  /// sensitive. Scans key+separator matches and consumes a value only for a
  /// sensitive key, so a harmless pair can never swallow a later one
  /// (`https://x.test/?token=abc` still redacts `abc`). A value starting with
  /// `[` is skipped, which leaves earlier `[REDACTED]` markers alone.
  String _redactPairs(String text) {
    final out = StringBuffer();
    var last = 0;
    for (final key in _pairKey.allMatches(text)) {
      if (key.start < last || !isSensitiveKey(key[1]!)) continue;
      final value = _pairValue.matchAsPrefix(text, key.end);
      if (value == null) continue;
      out
        ..write(text.substring(last, key.end))
        ..write(redacted);
      last = value.end;
    }
    return (out..write(text.substring(last))).toString();
  }

  Object? redactValue(Object? value) {
    try {
      return _redact(value, 0, Set<Object>.identity());
    } on Object {
      return unredactable;
    }
  }

  Object? _redact(Object? value, int depth, Set<Object> path) {
    if (value == null || value is num || value is bool) return value;
    if (value is String) return redactText(value);
    if (value is DateTime) return value.toIso8601String();
    if (value is Map || value is Iterable) {
      if (depth >= maxDepth) return '[Truncated]';
      if (!path.add(value)) return '[Circular]';
      try {
        if (value is Map) {
          return <String, Object?>{
            for (final entry in value.entries.take(maxItems))
              '${entry.key}': isSensitiveKey('${entry.key}')
                  ? redacted
                  : _redact(entry.value, depth + 1, path),
          };
        }
        return [
          for (final item in (value as Iterable).take(maxItems))
            _redact(item, depth + 1, path),
        ];
      } finally {
        path.remove(value);
      }
    }
    try {
      return redactText(value.toString());
    } on Object {
      return unredactable;
    }
  }
}
