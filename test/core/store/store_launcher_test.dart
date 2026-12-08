import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final env = Env.fromMap(Flavor.dev, const {
    'STORE_URL_ANDROID': 'https://play.google.com/store/apps/details?id=x',
    'STORE_URL_IOS': 'https://apps.apple.com/app/id1',
  });

  test('picks the store link for the platform', () {
    expect(
      storeUrlFor(env, TargetPlatform.android).toString(),
      'https://play.google.com/store/apps/details?id=x',
    );
    expect(
      storeUrlFor(env, TargetPlatform.iOS).toString(),
      'https://apps.apple.com/app/id1',
    );
  });

  test('null when the platform has no link', () {
    expect(
      storeUrlFor(Env.fromMap(Flavor.dev, const {}), TargetPlatform.android),
      isNull,
    );
  });
}
