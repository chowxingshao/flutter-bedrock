import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_test/flutter_test.dart';

String? redirect(
  String location, {
  bool authEnabled = true,
  bool signedIn = false,
  Set<String> permissions = const {},
  bool sessionExpired = false,
}) => bedrockRedirect(
  location: Uri.parse(location),
  authEnabled: authEnabled,
  signedIn: signedIn,
  permissions: permissions,
  sessionExpired: sessionExpired,
);

void main() {
  group('bedrockRedirect', () {
    test('an expired session goes to login from any page, carrying it', () {
      expect(
        redirect('/home?q=lamp', sessionExpired: true),
        '/login?from=${Uri.encodeComponent('/home?q=lamp')}',
      );
      expect(redirect('/login', sessionExpired: true), isNull);
      expect(
        redirect('/home', sessionExpired: true, authEnabled: false),
        isNull,
      );
    });

    test('reads stay public', () {
      expect(redirect('/home'), isNull);
      expect(redirect('/home?q=lamp'), isNull);
      expect(redirect('/items/1'), isNull);
    });

    test('writes require sign-in and carry the location', () {
      expect(
        redirect('/items/new'),
        '/login?from=${Uri.encodeComponent('/items/new')}',
      );
      expect(
        redirect('/items/1/edit'),
        '/login?from=${Uri.encodeComponent('/items/1/edit')}',
      );
    });

    test('writes require the permission', () {
      expect(
        redirect('/items/1/edit', signedIn: true, permissions: {'items.read'}),
        '/forbidden',
      );
      expect(
        redirect('/items/new', signedIn: true, permissions: {'items.write'}),
        isNull,
      );
    });

    test('nothing is protected while auth is off', () {
      expect(redirect('/items/new', authEnabled: false), isNull);
    });

    test('unknown paths are left to the router', () {
      expect(redirect('/nowhere'), isNull);
    });
  });

  test('requiresAuth follows signedIn and permission', () {
    expect(const RoutePolicy('/x').requiresAuth, isFalse);
    expect(const RoutePolicy('/x', signedIn: true).requiresAuth, isTrue);
    expect(const RoutePolicy('/x', permission: 'p').requiresAuth, isTrue);
  });

  test('policyFor: literals win by order, parameters match one segment', () {
    expect(policyFor('/items/new')?.permission, 'items.write');
    expect(policyFor('/items/42')?.pattern, '/items/:id');
    expect(policyFor('/items/42/edit')?.pattern, '/items/:id/edit');
    expect(policyFor('/home')?.shellTab, isTrue);
    expect(policyFor('/items/'), isNull);
    expect(policyFor('/items/1/edit/x'), isNull);
    expect(policyFor('/unknown'), isNull);
  });

  group('safeReturnPath', () {
    test('keeps known internal destinations and their query', () {
      expect(safeReturnPath('/items/1/edit'), '/items/1/edit');
      expect(safeReturnPath('/items/42'), '/items/42');
      expect(
        safeReturnPath('/home?q=lamp&status=active'),
        '/home?q=lamp&status=active',
      );
    });

    test('falls back to home for anything else', () {
      for (final from in [
        null,
        '',
        'https://evil.example',
        '//evil.example',
        'javascript:alert(1)',
        'items/1',
        '/unknown',
        '/items/1/edit/x',
      ]) {
        expect(safeReturnPath(from), '/home', reason: '$from');
      }
    });
  });
}
