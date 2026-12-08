import 'dart:convert';

/// Certificate pins (docs/security.md#certificate-pinning): for each host,
/// the base64 SHA-256 hashes of the leaf certificate's SubjectPublicKeyInfo.
///
/// Read from `CERT_PINS` (`host:pin,pin;host:pin,pin`) and
/// `CERT_PINS_EXPIRE` (`YYYY-MM-DD`, empty = never) by `Env`, and only while
/// `ENABLE_CERT_PINNING` is on.
class PinSet {
  PinSet(Map<String, Set<String>> pinsByHost, {this.expiresOn})
    : _pins = {
        for (final entry in pinsByHost.entries)
          entry.key.toLowerCase(): Set.unmodifiable(entry.value),
      };

  factory PinSet.parse(String pins, String expire) {
    final byHost = <String, Set<String>>{};
    for (final rawEntry in pins.split(';')) {
      final entry = rawEntry.trim();
      if (entry.isEmpty) continue;
      final colon = entry.indexOf(':');
      final host = colon < 0 ? '' : entry.substring(0, colon).trim();
      if (host.isEmpty) {
        throw const FormatException(
          'CERT_PINS entries must look like host:pin,pin',
        );
      }
      final pinList = entry.substring(colon + 1);
      if (RegExp(r'[*/:\s]').hasMatch(host) || pinList.contains(':')) {
        throw FormatException(
          'CERT_PINS: $host must be a bare host name '
          '(no wildcard, scheme, port or path)',
        );
      }
      final key = host.toLowerCase();
      if (byHost.containsKey(key)) {
        throw FormatException('CERT_PINS lists $key twice');
      }
      final hostPins = <String>{};
      for (final rawPin in pinList.split(',')) {
        final pin = rawPin.trim();
        if (pin.isEmpty) continue;
        if (_decodedLength(pin) != 32) {
          throw FormatException(
            'CERT_PINS: each pin for $key must be the base64 SHA-256 hash '
            'of a public key (32 bytes)',
          );
        }
        hostPins.add(pin);
      }
      if (hostPins.length < 2) {
        throw FormatException(
          'CERT_PINS: $key needs at least 2 different pins '
          '(the current key and a backup key)',
        );
      }
      byHost[key] = hostPins;
    }
    if (byHost.isEmpty) {
      throw const FormatException(
        'CERT_PINS must list at least one host while ENABLE_CERT_PINNING is on',
      );
    }
    return PinSet(byHost, expiresOn: _parseDate(expire));
  }

  final Map<String, Set<String>> _pins;

  /// The first day pins are no longer enforced (a UTC date; compared with the
  /// Kuala Lumpur calendar date). `null` = enforced forever.
  final DateTime? expiresOn;

  Iterable<String> get hosts => _pins.keys;

  /// The pins for [host] (case-insensitive), or `null` when it is not pinned.
  Set<String>? pinsFor(String host) => _pins[host.toLowerCase()];

  /// Whether [now] is on or after [expiresOn] in Kuala Lumpur (UTC+8, no
  /// daylight saving).
  bool isExpired(DateTime now) {
    final expires = expiresOn;
    if (expires == null) return false;
    final kl = now.toUtc().add(const Duration(hours: 8));
    final today = DateTime.utc(kl.year, kl.month, kl.day);
    return !today.isBefore(expires);
  }

  static int _decodedLength(String pin) {
    try {
      final decoded = base64.decode(pin);
      // Canonical standard base64 only (no URL-safe or unpadded forms).
      return base64.encode(decoded) == pin ? decoded.length : -1;
    } on FormatException {
      return -1;
    }
  }

  static DateTime? _parseDate(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match != null) {
      final year = int.parse(match[1]!);
      final month = int.parse(match[2]!);
      final day = int.parse(match[3]!);
      final date = DateTime.utc(year, month, day);
      if (date.year == year && date.month == month && date.day == day) {
        return date;
      }
    }
    throw const FormatException('CERT_PINS_EXPIRE must be a YYYY-MM-DD date');
  }
}
