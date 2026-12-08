import 'package:flutter/foundation.dart';

/// A `major.minor.patch` app version. Build metadata and pre-release suffixes
/// (`1.2.0+5`, `1.2.0-beta`) are stripped before parsing, and ordering is
/// numeric per part, so `1.2.10` is newer than `1.2.9`.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final _pattern = RegExp(r'^(\d+)\.(\d+)\.(\d+)$');

  /// The version in [raw], or null when it is not `major.minor.patch`.
  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    final core = raw.trim().split(RegExp('[-+]')).first;
    final match = _pattern.firstMatch(core);
    if (match == null) return null;
    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;
    return AppVersion(major, minor, patch);
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator <(AppVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}
