import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';

/// Translates low-level [DioException]s into the app's typed [AppException]
/// hierarchy. This is the single place that knows about HTTP/transport
/// details, so the rest of the app stays transport-agnostic.
///
/// This mapper makes **no assumptions** about your backend's error-body shape
/// (e.g. it doesn't assume ASP.NET Core ProblemDetails / ModelState). It maps
/// purely by HTTP status code and tries a handful of common JSON body
/// conventions (`message`/`error`/`detail`) to surface a server-provided
/// message when present, falling back to a generic message otherwise. Adjust
/// [_extractMessage]/[_extractCode]/[_extractValidationErrors] to match your
/// backend's actual error contract.
AppException mapDioException(DioException e) {
  // Checked before the type: Dio reports a rejected connection as `unknown`
  // (or `connectionError`), and the pin mismatch is the precise cause.
  if (e.error is CertificatePinMismatch) {
    return CertificatePinningException(
      'A secure connection to the server could not be verified.',
      cause: e,
      stackTrace: e.stackTrace,
    );
  }

  final response = e.response;
  final stackTrace = e.stackTrace;

  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return TimeoutException(
        'The request timed out. Please try again.',
        cause: e,
        stackTrace: stackTrace,
      );

    case DioExceptionType.cancel:
      return CancelledException(
        'The request was cancelled.',
        cause: e,
        stackTrace: stackTrace,
      );

    case DioExceptionType.connectionError:
      return NetworkException(
        'No internet connection. Check your network and try again.',
        cause: e,
        stackTrace: stackTrace,
      );

    case DioExceptionType.badCertificate:
      return NetworkException(
        'A secure connection could not be established.',
        cause: e,
        stackTrace: stackTrace,
      );

    case DioExceptionType.unknown:
      return UnknownException(
        'Something went wrong. Please try again.',
        cause: e,
        stackTrace: stackTrace,
      );

    case DioExceptionType.badResponse:
      return _mapStatus(response, e);
  }
}

AppException _mapStatus(Response<dynamic>? response, DioException e) {
  final status = response?.statusCode ?? 0;
  final data = response?.data;
  final serverMessage = _extractMessage(data);
  final serverCode = _extractCode(data);

  if (status == 401) {
    return UnauthorizedException(
      serverMessage ?? 'Your session has expired. Please sign in again.',
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status == 403) {
    return ForbiddenException(
      serverMessage ?? 'You do not have permission to perform this action.',
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status == 409) {
    return ConflictException(
      serverMessage ?? 'This action conflicts with the current state.',
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status == 404) {
    return NotFoundException(
      serverMessage ?? 'The requested resource was not found.',
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status == 400 || status == 422) {
    return ValidationException(
      serverMessage ?? 'Some of the information provided is invalid.',
      errors: _extractValidationErrors(data),
      details: _extractDetails(data),
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status == 503) {
    // Treated as a maintenance window by default. Planned maintenance
    // is announced by the version policy instead (docs/app-gates.md). Swap this
    // mapping out if your backend never returns 503 for maintenance.
    return MaintenanceException(
      'The service is updating. Please try again in a moment.',
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  if (status >= 500) {
    return ServerException(
      serverMessage ?? 'The server encountered an error. Please try later.',
      statusCode: status,
      code: serverCode,
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
  return UnknownException(
    serverMessage ?? 'Unexpected error (HTTP $status).',
    code: serverCode,
    cause: e,
    stackTrace: e.stackTrace,
  );
}

/// A loose heuristic for a machine-readable error code shaped like
/// `Domain.Reason` (dotted identifiers). Used to tell a real code apart from a
/// human-readable title when a backend puts codes in a `title` field.
final _errorCodePattern = RegExp(r'^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z0-9]+)+$');

/// Pulls a human message out of a handful of common JSON error-body shapes.
///
/// Prefers `message`/`error`/`detail` (the localized, user-facing text).
/// Falls back to `title` only when it is *not* a machine code. Adjust this to
/// match your backend's actual error contract.
String? _extractMessage(dynamic data) {
  if (data is Map) {
    final detail = data['message'] ?? data['error'] ?? data['detail'];
    if (detail is String && detail.isNotEmpty) return detail;
    final title = data['title'];
    if (title is String &&
        title.isNotEmpty &&
        !_errorCodePattern.hasMatch(title)) {
      return title;
    }
  }
  // A plain-string body (some endpoints return a bare message) — but never an
  // HTML page (e.g. a proxy/error page), which would dump raw markup into the
  // UI.
  if (data is String && data.isNotEmpty && !_looksLikeHtml(data)) return data;
  return null;
}

/// Whether [text] is (the start of) an HTML document rather than a message.
bool _looksLikeHtml(String text) {
  final head = text.trimLeft().toLowerCase();
  return head.startsWith('<!doctype html') ||
      head.startsWith('<html') ||
      head.startsWith('<h1') ||
      head.startsWith('<');
}

/// Extracts a backend's machine-readable error code, if any. Prefers explicit
/// `code`/`errorCode` fields, then falls back to a code-shaped `title`.
String? _extractCode(dynamic data) {
  if (data is Map) {
    final explicit = data['code'] ?? data['errorCode'];
    if (explicit is String && explicit.isNotEmpty) return explicit;
    final title = data['title'];
    if (title is String && _errorCodePattern.hasMatch(title)) return title;
  }
  return null;
}

/// The handful of envelope member names this mapper already understands —
/// everything else in the body is treated as a custom **extension** field the
/// backend attached.
const _standardProblemKeys = {
  'type',
  'title',
  'status',
  'detail',
  'instance',
  'errors',
  'code',
  'errorCode',
  'message',
  'error',
  'traceId',
};

/// Extracts any non-standard top-level fields (e.g. domain-specific extension
/// data) as a raw map, so a client can build a localized message from them.
/// Empty when there are none.
Map<String, dynamic> _extractDetails(dynamic data) {
  if (data is! Map) return const {};
  final out = <String, dynamic>{};
  data.forEach((key, value) {
    final name = key.toString();
    if (!_standardProblemKeys.contains(name)) out[name] = value;
  });
  return out;
}

/// Parses a `errors: { field: [messages] }` shaped body (a common convention,
/// e.g. ASP.NET Core ModelState / ProblemDetails) into a field -> messages
/// map. Adjust this if your backend uses a different validation-error shape.
Map<String, List<String>> _extractValidationErrors(dynamic data) {
  if (data is! Map) return const {};
  final details = data['details'];
  final errors = data['errors'] ?? (details is Map ? details['fields'] : null);
  if (errors is! Map) return const {};

  return errors.map((key, value) {
    final messages = value is List
        ? value.map((e) => e.toString()).toList()
        : <String>[value.toString()];
    return MapEntry(key.toString(), messages);
  });
}
