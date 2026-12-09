import 'dart:convert';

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
