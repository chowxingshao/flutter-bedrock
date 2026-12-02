import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockSession extends Mock implements SessionManager {}

class _Handler extends RequestInterceptorHandler {}

void main() {
  late _MockSession session;
  late AuthInterceptor interceptor;

  setUp(() {
    session = _MockSession();
    interceptor = AuthInterceptor(sessionManager: session);
  });

  RequestOptions pass(RequestOptions options) {
    interceptor.onRequest(options, _Handler());
    return options;
  }

  test('attaches the bearer token', () {
    when(() => session.sessionToken).thenReturn('t');
    final o = pass(RequestOptions(path: '/x'));
    expect(o.headers['Authorization'], 'Bearer t');
  });

  test('skip stays skipped when the same options are replayed', () {
    when(() => session.sessionToken).thenReturn('t');
    final o = RequestOptions(path: '/x', headers: BaseApi.skipAuth);
    pass(o);
    pass(o);
    expect(o.headers.containsKey('Authorization'), isFalse);
    expect(o.headers.containsKey(AuthInterceptor.skipAuthHeader), isFalse);
  });

  test('a caller-supplied Authorization survives on a skipped request', () {
    when(() => session.sessionToken).thenReturn('t');
    final o = RequestOptions(
      path: '/x',
      headers: {...BaseApi.skipAuth, 'Authorization': 'Basic abc'},
    );
    pass(o);
    pass(o);
    expect(o.headers['Authorization'], 'Basic abc');
  });

  test('a token attached on pass one is removed after logout', () {
    when(() => session.sessionToken).thenReturn('t');
    final o = pass(RequestOptions(path: '/x'));
    expect(o.headers['Authorization'], 'Bearer t');
    when(() => session.sessionToken).thenReturn(null);
    pass(o);
    expect(o.headers.containsKey('Authorization'), isFalse);
  });

  test('a caller Authorization is kept when there is no session', () {
    when(() => session.sessionToken).thenReturn(null);
    final o = pass(
      RequestOptions(path: '/x', headers: {'Authorization': 'Basic abc'}),
    );
    expect(o.headers['Authorization'], 'Basic abc');
  });
}
