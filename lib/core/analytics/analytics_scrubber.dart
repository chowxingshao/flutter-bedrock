import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/logging/redactor.dart';

/// The outcome of [AnalyticsScrubber.scrub].
class ScrubResult {
  const ScrubResult.accepted(AnalyticsEvent this.event, this.changedKeys)
    : rejected = null;

  const ScrubResult.rejected(String this.rejected)
    : event = null,
      changedKeys = const [];

  /// The event to send, or `null` when it was rejected.
  final AnalyticsEvent? event;

  /// Why the event was rejected.
  final String? rejected;

  /// Param keys that were dropped or whose value was replaced.
  final List<String> changedKeys;
}

/// Validates an event and removes personal data before any sink sees it
/// (docs/product-services.md, "Personal data").
abstract final class AnalyticsScrubber {
  static const int maxParams = 25;
  static const int maxStringLength = 100;

  static final RegExp _name = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
  static const List<String> _reservedPrefixes = ['firebase_', 'google_', 'ga_'];

  /// A key is personal when, with underscores removed, it contains one of
  /// these, or equals one of [_personalExact].
  static const List<String> _personalWords = [
    'email',
    'phone',
    'mobile',
    'name',
    'address',
    'birth',
    'dob',
    'nric',
    'passport',
    'ssn',
    'postcode',
  ];
  static const List<String> _personalExact = ['ic'];

  static final RegExp _email = RegExp(r'\S+@\S+\.\S+');
  static final RegExp _phoneShape = RegExp(r'^[\d\s+\-().]+$');
  static final RegExp _digit = RegExp(r'\d');
  static const Redactor _redactor = Redactor();

  /// Whether [name] is a valid event or param name.
  static bool isValidName(String name) =>
      _name.hasMatch(name) && !_reservedPrefixes.any(name.startsWith);

  static ScrubResult scrub(AnalyticsEvent event) {
    final name = event.name;
    if (!isValidName(name)) {
      return ScrubResult.rejected('invalid event name "${_safe(name)}"');
    }
    if (event.params.length > maxParams) {
      return ScrubResult.rejected(
        '${_safe(name)} has ${event.params.length} params; at most $maxParams',
      );
    }
    for (final MapEntry(:key, :value) in event.params.entries) {
      if (!isValidName(key)) {
        return ScrubResult.rejected(
          '$name has an invalid param name "${_safe(key)}"',
        );
      }
      if (value is! String && value is! num && value is! bool) {
        return ScrubResult.rejected(
          '$name.$key is a ${value.runtimeType}; use String, num or bool',
        );
      }
    }

    final changed = <String>[];
    final params = <String, Object>{};
    for (final MapEntry(:key, :value) in event.params.entries) {
      if (_isPersonalKey(key)) {
        changed.add(key);
        continue;
      }
      if (value is String) {
        final cleaned = _looksPersonal(value)
            ? Redactor.redacted
            : _redactor.redactText(value);
        if (cleaned != value) changed.add(key);
        params[key] = cleaned.length > maxStringLength
            ? cleaned.substring(0, maxStringLength)
            : cleaned;
      } else {
        params[key] = value;
      }
    }
    return ScrubResult.accepted(
      AnalyticsEvent(name, Map.unmodifiable(params)),
      List.unmodifiable(changed),
    );
  }

  static final RegExp _unsafe = RegExp('[^a-z0-9_]');

  /// A name safe to log: cut to 40 characters, odd characters shown as `?`.
  static String _safe(String text) =>
      (text.length > 40 ? text.substring(0, 40) : text).replaceAll(
        _unsafe,
        '?',
      );

  static bool _isPersonalKey(String key) {
    final normalised = key.replaceAll('_', '');
    return _personalExact.contains(normalised) ||
        _personalWords.any(normalised.contains);
  }

  static bool _looksPersonal(String value) {
    if (_email.hasMatch(value)) return true;
    final trimmed = value.trim();
    return _phoneShape.hasMatch(trimmed) &&
        _digit.allMatches(trimmed).length >= 9;
  }
}
