import 'package:flutter_bedrock/core/error/app_exception.dart';

/// A type-safe wrapper around an operation that can either succeed with a
/// value of type [T] or fail with an [AppException].
///
/// Repositories and [BaseApi] return `Result<T>` instead of throwing, so the
/// presentation layer is forced to handle both outcomes explicitly (the
/// compiler enforces exhaustiveness when you `switch` over it).
///
/// ```dart
/// final result = await repository.fetchProfile();
/// switch (result) {
///   case Success(:final value):
///     // use value
///   case Failure(:final error):
///     // show error.message
/// }
/// ```
sealed class Result<T> {
  const Result();

  /// Wraps [value] in a [Success].
  const factory Result.success(T value) = Success<T>;

  /// Wraps [error] in a [Failure].
  const factory Result.failure(AppException error) = Failure<T>;
}

/// The successful outcome, holding the produced [value].
final class Success<T> extends Result<T> {
  const Success(this.value);

  final T value;
}

/// The failed outcome, holding the [error] that occurred.
final class Failure<T> extends Result<T> {
  const Failure(this.error);

  final AppException error;
}

/// Ergonomic helpers for consuming a [Result] without an explicit `switch`.
extension ResultX<T> on Result<T> {
  /// Whether this result is a [Success].
  bool get isSuccess => this is Success<T>;

  /// Whether this result is a [Failure].
  bool get isFailure => this is Failure<T>;

  /// The value if successful, otherwise `null`.
  T? get valueOrNull => switch (this) {
    Success(:final value) => value,
    Failure() => null,
  };

  /// The error if failed, otherwise `null`.
  AppException? get errorOrNull => switch (this) {
    Success() => null,
    Failure(:final error) => error,
  };

  /// Collapses both branches into a single value of type [R].
  R when<R>({
    required R Function(T value) success,
    required R Function(AppException error) failure,
  }) => switch (this) {
    Success(:final value) => success(value),
    Failure(:final error) => failure(error),
  };

  /// Transforms the success value while preserving a failure unchanged.
  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Success(:final value) => Success(transform(value)),
    Failure(:final error) => Failure(error),
  };

  /// Returns the success value or the result of [orElse] for a failure.
  T getOrElse(T Function(AppException error) orElse) => switch (this) {
    Success(:final value) => value,
    Failure(:final error) => orElse(error),
  };
}
