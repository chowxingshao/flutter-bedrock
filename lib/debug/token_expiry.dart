import 'dart:convert';

/// Dart's DateTime range: 8.64e15 milliseconds either side of the epoch.
const _maxDateTimeMs = 8.64e15;

/// The `exp` claim of a JWT, or `null` when [token] is not a JWT with a
/// numeric `exp`. Only the time leaves this function: never log, show or
/// return any part of the token.
DateTime? jwtExpiry(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return null;
    final exp = payload['exp'];
    if (exp is! num) return null;
    // The token is untrusted. Bound exp before multiplying: an integer exp
    // would wrap in 64-bit arithmetic. Anything DateTime cannot represent
    // is unknown.
    if (!exp.isFinite || exp.abs() > _maxDateTimeMs / 1000) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      (exp * 1000).round(),
      isUtc: true,
    );
  } on FormatException {
    return null;
  }
}

/// When [token] expires: from its JWT `exp`, else from [mockExpiry] (the
/// demo backend's own format), else `null` (opaque token).
DateTime? tokenExpiry(
  String? token, {
  DateTime? Function(String token)? mockExpiry,
}) {
  if (token == null || token.isEmpty) return null;
  return jwtExpiry(token) ?? mockExpiry?.call(token);
}
