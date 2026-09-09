/// JSON converters that bridge the .NET backend's date conventions to Dart.
///
/// Only **`DateOnly`** values need a converter: calendar dates with no time,
/// serialized as `yyyy-MM-dd` (e.g. leave start/end dates, policy effective
/// dates). Use [DateOnlyConverter] / [NullableDateOnlyConverter].
///
/// Plain timestamps (e.g. `createdOn`) need no converter — the backend and all
/// clients run in the same timezone (Malaysia, UTC+8), so json_serializable's
/// built-in `DateTime.parse` handles them directly.
///
/// Annotate Freezed/json_serializable date-only fields with the converter:
///
/// ```dart
/// @DateOnlyConverter() required DateTime startDate,
/// ```
library;

import 'package:json_annotation/json_annotation.dart';

String _formatDateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Maps a backend `DateOnly` (`yyyy-MM-dd`) to a [DateTime] and back.
///
/// Read values have a zero time component; written values drop the time, so a
/// round-trip never leaks an unintended time-of-day to the server.
class DateOnlyConverter implements JsonConverter<DateTime, String> {
  const DateOnlyConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json);

  @override
  String toJson(DateTime object) => _formatDateOnly(object);
}

/// Nullable variant of [DateOnlyConverter] for optional date fields.
class NullableDateOnlyConverter implements JsonConverter<DateTime?, String?> {
  const NullableDateOnlyConverter();

  @override
  DateTime? fromJson(String? json) =>
      (json == null || json.isEmpty) ? null : DateTime.parse(json);

  @override
  String? toJson(DateTime? object) =>
      object == null ? null : _formatDateOnly(object);
}
