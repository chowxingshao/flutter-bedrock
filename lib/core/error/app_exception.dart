/// A sealed hierarchy of all errors that can flow through the app.
///
/// Lower layers (network, cache) translate raw exceptions (e.g. [DioException],
/// platform errors) into one of these typed variants via the error mapper, so
/// the rest of the app never has to reason about transport-specific failures.
///
/// Every variant carries a human-readable [message] (safe to surface to the UI
/// as a fallback) and an optional machine-readable [code] from the backend.
sealed class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause, this.stackTrace});

  /// Human-readable, user-safe description of the failure.
  final String message;

  /// Optional backend error code (e.g. `SOME_DOMAIN_ERROR`).
  final String? code;

  /// The original error that triggered this exception, if any.
  final Object? cause;

  /// Stack trace captured at the point the original error was caught.
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

/// No connectivity / host unreachable / socket errors.
final class NetworkException extends AppException {
  const NetworkException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// A pinned host's certificate did not match its pins
/// (docs/security.md#certificate-pinning). The request was never sent. Not
/// retried, not treated as offline, and does not end the session.
final class CertificatePinningException extends AppException {
  const CertificatePinningException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// The request exceeded the configured connect/receive timeout.
final class TimeoutException extends AppException {
  const TimeoutException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// HTTP 401 — the session is missing or expired; the user must sign in again.
final class UnauthorizedException extends AppException {
  const UnauthorizedException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// HTTP 403 — the user is authenticated but lacks the role/policy required for
/// this action. Distinct from [UnauthorizedException]: signing in again will
/// not help.
final class ForbiddenException extends AppException {
  const ForbiddenException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// HTTP 409 — the request conflicts with the current server state, typically an
/// illegal domain transition.
final class ConflictException extends AppException {
  const ConflictException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// HTTP 503 — the backend is temporarily unavailable, typically during a
/// deploy/maintenance window. Distinct from [ServerException]: it's expected
/// and transient. `AppErrorView` shows it as localized maintenance text; planned
/// maintenance covers the whole app through the app gate (docs/app-gates.md).
final class MaintenanceException extends AppException {
  const MaintenanceException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// HTTP 5xx — the backend failed to process a valid request.
final class ServerException extends AppException {
  const ServerException(
    super.message, {
    this.statusCode,
    super.code,
    super.cause,
    super.stackTrace,
  });

  final int? statusCode;
}

/// HTTP 400/422 — request was rejected due to invalid input.
///
/// [errors] maps field names to their validation messages. [details] carries
/// any extra error-body fields the backend attached, so the client can build
/// its own localized message from the raw values.
final class ValidationException extends AppException {
  const ValidationException(
    super.message, {
    this.errors = const {},
    this.details = const {},
    super.code,
    super.cause,
    super.stackTrace,
  });

  final Map<String, List<String>> errors;
  final Map<String, dynamic> details;
}

/// A requested resource was not found (HTTP 404).
final class NotFoundException extends AppException {
  const NotFoundException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// The request was cancelled (e.g. widget disposed mid-flight).
final class CancelledException extends AppException {
  const CancelledException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// Anything we could not classify. Treat as a bug to investigate.
final class UnknownException extends AppException {
  const UnknownException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}
