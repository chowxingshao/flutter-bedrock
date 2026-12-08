import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The installed build's version (`1.2.3`) and build number (`45`), read
/// once at startup. [unknown] when the platform could not say; the app gate
/// then never blocks on version (docs/app-gates.md).
@immutable
class AppInfo {
  const AppInfo({required this.version, required this.buildNumber});

  static const unknown = AppInfo(version: '', buildNumber: '');

  final String version;
  final String buildNumber;

  bool get isKnown => version.isNotEmpty;

  /// Reads the installed version; never throws.
  static Future<AppInfo> load({
    Future<PackageInfo> Function() read = PackageInfo.fromPlatform,
  }) async {
    try {
      final info = await read();
      return AppInfo(version: info.version, buildNumber: info.buildNumber);
    } on Object {
      return unknown;
    }
  }
}
