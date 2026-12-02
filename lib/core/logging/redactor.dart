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
/// * **Text** — cookie headers, URL userinfo, `Bearer`/`Basic` credentials,
///   JWT-shaped strings, and `key=value` / `key: value` / JSON pairs with a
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

  /// Normalised needles per instance. A const constructor cannot hold a
  /// computed field, so the list is built on first use and cached here.
  static final Expando<List<String>> _needleCache = Expando<List<String>>();

  static final RegExp _nonAlphanumeric = RegExp('[^a-z0-9]');
  static final RegExp _cookieHeader = RegExp(
    r'\b(set-cookie|cookie)\s*:[^\n]*',
    caseSensitive: false,
  );
  static final RegExp _userinfo = RegExp(
    r'\b([a-z][a-z0-9+.\-]*://)[^\s/@]+@',
    caseSensitive: false,
  );

  /// Key with an optional quote style: bare, `"key"`, `'key'` or `\"key\"`.
  /// Group 1 is the opening quote token, group 2 the key, group 3 the
  /// separator (`:` or `=`, with optional spaces or tabs around it).
  static final RegExp _pairKey = RegExp(
    r'''(\\?["']?)([A-Za-z0-9_\-]{1,64})\1([ \t]*[=:][ \t]*)''',
  );

  /// Quoted or bracketed value at the start of a match. Group 1 is an escaped
  /// `\"...\"` string, group 2 a `"..."` string, group 3 a `'...'` string and
  /// group 4 a non-nested `[...]` or `{...}`.
  static final RegExp _quotedValue = RegExp(
    r'''\\"((?:[^\\]|\\(?!"))*?)\\"|"((?:[^"\\]|\\.)*)"|'([^']*)'|(\[[^\[\]]*\]|\{[^{}]*\})''',
  );

  /// Unquoted value after `:`. Runs to the first `,` `;` `&` `)` `}` `]` or
  /// newline, trailing spaces trimmed, so multi-word values are covered.
  static final RegExp _colonUnquoted = RegExp(
    r'''[^,;&)\]}\r\n]*[^,;&)\]}\r\n \t]''',
  );

  /// Unquoted value after `=`. Stops at whitespace as query strings do.
  static final RegExp _equalsUnquoted = RegExp(
    r'''[^\s&,;"'})\[\]]+''',
  );

  static final RegExp _bearer = RegExp(
    r'\b(Bearer)\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );

  /// `Basic` must be followed by a base64-looking token of at least 8 chars
  /// that contains a digit, an upper-case letter or `+ / =`, so prose such as
  /// "basic settings" is left alone. The word itself is matched in either case
  /// explicitly, so the lookahead stays case-sensitive.
  static final RegExp _basic = RegExp(
    r'\b([Bb][Aa][Ss][Ii][Cc])\s+(?=[A-Za-z0-9+/=]*[0-9A-Z+/=])[A-Za-z0-9+/=]{8,}',
  );
  static final RegExp _jwt = RegExp(
    r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*',
  );

  static String _normalise(String key) =>
      key.toLowerCase().replaceAll(_nonAlphanumeric, '');

  List<String> get _needles => _needleCache[this] ??= [
    ...defaultKeys,
    ...extraKeys.map(_normalise),
  ];

  bool isSensitiveKey(String key) {
    final normalised = _normalise(key);
    if (normalised.isEmpty) return false;
    for (final needle in _needles) {
      if (needle.isNotEmpty && normalised.contains(needle)) return true;
    }
    return false;
  }

  String redactText(String text) {
    try {
      var out = text.length > maxTextLength
          ? '${text.substring(0, maxTextLength)}…[truncated]'
          : text;
      // Cookie and userinfo first: they span text the pair scan would split.
      out = out
          .replaceAllMapped(_cookieHeader, (m) => '${m[1]}: $redacted')
          .replaceAllMapped(_userinfo, (m) => '${m[1]}$redacted@');
      // Pairs before the credential schemes, so `Authorization: Bearer x` is
      // consumed whole as one value under a sensitive key.
      out = _redactPairs(out)
          .replaceAllMapped(_bearer, (m) => '${m[1]} $redacted')
          .replaceAllMapped(_basic, (m) => '${m[1]} $redacted')
          .replaceAll(_jwt, redacted);
      return out;
    } on Object {
      return unredactable;
    }
  }

  /// Replaces the value of every pair whose key is sensitive. Scans
  /// key+separator matches and consumes a value only for a sensitive key, so a
  /// harmless pair can never swallow a later one (`https://x.test/?token=abc`
  /// still redacts `abc`). A value that is already literally `[REDACTED]` is
  /// left as it is.
  String _redactPairs(String text) {
    final out = StringBuffer();
    var last = 0;
    for (final key in _pairKey.allMatches(text)) {
      if (key.start < last || !isSensitiveKey(key[2]!)) continue;
      final value = _valueAt(text, key.end, key[3]!.contains(':'));
      if (value == null || value.inner == redacted) continue;
      out
        ..write(text.substring(last, key.end))
        ..write(value.replacement);
      last = value.end;
    }
    return (out..write(text.substring(last))).toString();
  }

  /// Finds the value starting at [start]. Quoted strings keep their quotes
  /// (`"x"` becomes `"[REDACTED]"`, `\"x\"` becomes `\"[REDACTED]\"`), single
  /// quoted strings and every other kind of value become a bare [redacted].
  static _Value? _valueAt(String text, int start, bool colon) {
    final quoted = _quotedValue.matchAsPrefix(text, start);
    if (quoted != null) {
      if (quoted[1] != null) {
        return _Value(quoted.end, quoted[1]!, '\\"$redacted\\"');
      }
      if (quoted[2] != null) {
        return _Value(quoted.end, quoted[2]!, '"$redacted"');
      }
      if (quoted[3] != null) {
        return _Value(quoted.end, quoted[3]!, redacted);
      }
      return _Value(quoted.end, quoted[4]!, redacted);
    }
    final bare = (colon ? _colonUnquoted : _equalsUnquoted).matchAsPrefix(
      text,
      start,
    );
    return bare == null ? null : _Value(bare.end, bare[0]!, redacted);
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

/// A value found after a sensitive key: where it ends, its unwrapped content
/// (used to spot an existing `[REDACTED]`) and the text that replaces it.
class _Value {
  const _Value(this.end, this.inner, this.replacement);

  final int end;
  final String inner;
  final String replacement;
}
