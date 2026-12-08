import 'package:flutter_bedrock/app/router/push_tap_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? location(Object? deepLink) =>
      pushTapLocation({'type': 'x', 'deepLink': ?deepLink});

  test('app-relative paths with a route are accepted, query kept', () {
    expect(location('/items/42'), '/items/42');
    expect(location('/items/42/edit'), '/items/42/edit');
    expect(location('/home?q=lamp'), '/home?q=lamp');
    expect(location('/settings'), '/settings');
  });

  test('anything else is refused', () {
    for (final bad in <Object?>[
      null,
      '',
      42,
      'items/42',
      '//evil.example/items/1',
      'https://links.example.com/items/1',
      'bedrock://app/items/1',
      'javascript:alert(1)',
      '/nowhere',
      '/forbidden',
      '/login',
      '%',
    ]) {
      expect(location(bad), isNull, reason: '$bad');
    }
  });
}
