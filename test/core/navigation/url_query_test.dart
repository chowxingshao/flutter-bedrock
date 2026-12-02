import 'package:flutter_bedrock/core/navigation/url_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('locationWith gives the bare path for empty params', () {
    expect(locationWith('/home', const {}), '/home');
  });

  test('locationWith encodes params as a query string', () {
    expect(
      locationWith('/home', const {'q': 'desk lamp', 'status': 'active'}),
      '/home?q=desk+lamp&status=active',
    );
  });

  test('locationWith output parses back to the same params', () {
    final uri = Uri.parse(locationWith('/x', const {'q': 'a&b=c'}));
    expect(uri.queryParameters, {'q': 'a&b=c'});
  });
}
