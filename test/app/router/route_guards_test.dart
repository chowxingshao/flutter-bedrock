import 'package:flutter_bedrock/app/router/route_guards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads stay public and writes require identity and permission', () {
    expect(
      bedrockRedirect(
        location: '/home',
        authEnabled: true,
        signedIn: false,
        permissions: {},
      ),
      isNull,
    );
    expect(
      bedrockRedirect(
        location: '/items/new',
        authEnabled: true,
        signedIn: false,
        permissions: {},
      ),
      startsWith('/login?from='),
    );
    expect(
      bedrockRedirect(
        location: '/items/1/edit',
        authEnabled: true,
        signedIn: true,
        permissions: {'items.read'},
      ),
      '/forbidden',
    );
    expect(
      bedrockRedirect(
        location: '/items/new',
        authEnabled: true,
        signedIn: true,
        permissions: {'items.write'},
      ),
      isNull,
    );
    expect(
      bedrockRedirect(
        location: '/items/new',
        authEnabled: false,
        signedIn: false,
        permissions: {},
      ),
      isNull,
    );
  });
  test('login return paths cannot escape the app', () {
    expect(safeReturnPath('https://evil.example'), '/home');
    expect(safeReturnPath('//evil.example'), '/home');
    expect(safeReturnPath('/items/1/edit'), '/items/1/edit');
  });
}
