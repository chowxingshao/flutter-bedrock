import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  test('reads version and build number', () async {
    final info = await AppInfo.load(
      read: () async => PackageInfo(
        appName: 'Bedrock',
        packageName: 'com.example',
        version: '1.2.3',
        buildNumber: '45',
      ),
    );
    expect(info.version, '1.2.3');
    expect(info.buildNumber, '45');
    expect(info.isKnown, isTrue);
  });

  test('a platform failure gives unknown instead of throwing', () async {
    final info = await AppInfo.load(read: () async => throw StateError('x'));
    expect(info, same(AppInfo.unknown));
    expect(info.isKnown, isFalse);
  });
}
