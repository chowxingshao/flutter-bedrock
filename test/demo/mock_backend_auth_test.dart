import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late MockBackend backend;

  setUp(() {
    now = DateTime.utc(2026, 12, 4, 9);
    backend = MockBackend(clock: () => now, requireAuth: true);
  });

  Future<Map<String, dynamic>> login() async {
    final response = await backend.handle(
      method: 'POST',
      path: '/auth/login',
      body: {'email': 'admin@example.com', 'password': 'demo1234'},
    );
    return response.body! as Map<String, dynamic>;
  }

  Future<MockResponse> me(String token) => backend.handle(
    method: 'GET',
    path: '/auth/me',
    headers: {'Authorization': 'Bearer $token'},
  );

  Future<MockResponse> refresh(String token) => backend.handle(
    method: 'POST',
    path: '/auth/refresh',
    body: {'refreshToken': token},
  );

  test('login returns an access and a refresh token', () async {
    final session = await login();
    expect(session['token'], isA<String>());
    expect(session['refreshToken'], isA<String>());
    expect((await me(session['token'] as String)).statusCode, 200);
  });

  test('an access token expires after its lifetime', () async {
    final session = await login();
    now = now.add(const Duration(minutes: 2));
    final response = await me(session['token'] as String);
    expect(response.statusCode, 401);
    expect((response.body! as Map)['code'], 'SESSION_EXPIRED');
  });

  test(
    'refresh rotates the pair and the old refresh token is single-use',
    () async {
      final session = await login();
      final first = await refresh(session['refreshToken'] as String);
      expect(first.statusCode, 200);
      final rotated = first.body! as Map<String, dynamic>;
      expect(rotated['token'], isNot(session['token']));
      expect((await me(rotated['token'] as String)).statusCode, 200);

      final reused = await refresh(session['refreshToken'] as String);
      expect(reused.statusCode, 401);
      expect((reused.body! as Map)['code'], 'REFRESH_INVALID');
    },
  );

  test('a refresh token expires after its lifetime', () async {
    final session = await login();
    now = now.add(const Duration(days: 7));
    expect((await refresh(session['refreshToken'] as String)).statusCode, 401);
  });

  test(
    'an expired bearer on a read is refused; no bearer stays public',
    () async {
      final session = await login();
      now = now.add(const Duration(minutes: 3));
      final withBearer = await backend.handle(
        method: 'GET',
        path: '/items',
        headers: {'Authorization': 'Bearer ${session['token']}'},
      );
      expect(withBearer.statusCode, 401);
      final anonymous = await backend.handle(method: 'GET', path: '/items');
      expect(anonymous.statusCode, 200);
    },
  );

  test(
    'expireAccessTokens keeps refresh working; expireAllSessions does not',
    () async {
      final session = await login();
      backend.expireAccessTokens();
      expect((await me(session['token'] as String)).statusCode, 401);
      final renewed = await refresh(session['refreshToken'] as String);
      expect(renewed.statusCode, 200);
      final next = renewed.body! as Map<String, dynamic>;
      expect((await me(next['token'] as String)).statusCode, 200);

      backend.expireAllSessions();
      expect((await refresh(next['refreshToken'] as String)).statusCode, 401);
    },
  );

  test('logout with a dead access token is refused', () async {
    final session = await login();
    backend.expireAccessTokens();
    final response = await backend.handle(
      method: 'POST',
      path: '/auth/logout',
      headers: {'Authorization': 'Bearer ${session['token']}'},
    );
    expect(response.statusCode, 401);
  });

  test('a token from a previous app run is still understood', () async {
    final session = await login();
    final restarted = MockBackend(clock: () => now, requireAuth: true);
    final response = await restarted.handle(
      method: 'GET',
      path: '/auth/me',
      headers: {'Authorization': 'Bearer ${session['token']}'},
    );
    expect(response.statusCode, 200);
  });
}
