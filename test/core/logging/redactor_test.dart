import 'package:flutter_bedrock/core/logging/redactor.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingToString {
  @override
  String toString() => throw StateError('boom');
}

void main() {
  const redactor = Redactor();

  group('isSensitiveKey', () {
    test('matches defaults ignoring case, dashes and underscores', () {
      for (final key in [
        'password',
        'Password',
        'new_password',
        'accessToken',
        'refresh-token',
        'Authorization',
        'Set-Cookie',
        'clientSecret',
        'api_key',
        'X-Api-Key',
      ]) {
        expect(redactor.isSensitiveKey(key), isTrue, reason: key);
      }
    });

    test('leaves ordinary keys alone', () {
      for (final key in ['email', 'name', 'author', 'id', 'status', '']) {
        expect(redactor.isSensitiveKey(key), isFalse, reason: key);
      }
    });

    test('accepts extra keys', () {
      const custom = Redactor(extraKeys: ['national_id']);
      expect(custom.isSensitiveKey('nationalId'), isTrue);
      expect(redactor.isSensitiveKey('nationalId'), isFalse);
    });
  });

  group('redactText', () {
    test('scrubs bearer and basic credentials', () {
      expect(
        redactor.redactText('Authorization: Bearer abc.def-123'),
        isNot(contains('abc.def-123')),
      );
      expect(
        redactor.redactText('sent Basic dXNlcjpwYXNz to server'),
        'sent Basic [REDACTED] to server',
      );
    });

    test('scrubs JWT-shaped strings anywhere', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.c2lnbmF0dXJlX3ZhbHVl';
      expect(redactor.redactText('token was $jwt!'), isNot(contains(jwt)));
    });

    test('scrubs key=value, key: value and JSON pairs with sensitive keys', () {
      expect(
        redactor.redactText('GET /login?user=bob&password=hunter2&x=1'),
        'GET /login?user=bob&password=[REDACTED]&x=1',
      );
      expect(
        redactor.redactText('{email: a@b.c, password: hunter2}'),
        '{email: a@b.c, password: [REDACTED]}',
      );
      expect(
        redactor.redactText('{"email":"a@b.c","refresh_token":"r-1"}'),
        '{"email":"a@b.c","refresh_token":"[REDACTED]"}',
      );
      expect(
        redactor.redactText("apiKey: 'quoted value'"),
        'apiKey: [REDACTED]',
      );
    });

    test('scrubs whole cookie headers', () {
      final out = redactor.redactText('Cookie: sid=abc; theme=dark');
      expect(out, isNot(contains('abc')));
      expect(out, isNot(contains('dark')));
    });

    test('leaves harmless text untouched', () {
      const text = 'Loaded 12 items for user=bob in 30ms';
      expect(redactor.redactText(text), text);
    });

    test('truncates very large input instead of hanging', () {
      final huge = 'a' * (1024 * 1024);
      final watch = Stopwatch()..start();
      final out = redactor.redactText(huge);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(out.length, lessThan(huge.length));
      expect(out, endsWith('…[truncated]'));
    });

    test('redacts bracketed list values such as header maps', () {
      final out = redactor.redactText('{x-api-key: [abc123]}');
      expect(out, isNot(contains('abc123')));
      expect(out, '{x-api-key: [REDACTED]}');
      expect(
        redactor.redactText('{password: [hunter2]}'),
        '{password: [REDACTED]}',
      );
      final auth = redactor.redactText('{authorization: [Token xyz]}');
      expect(auth, isNot(contains('xyz')));
      expect(auth, '{authorization: [REDACTED]}');
    });

    test('redacts multi-word unquoted values up to a delimiter', () {
      expect(
        redactor.redactText('Authorization: Token abc123'),
        'Authorization: [REDACTED]',
      );
      expect(
        redactor.redactText('{password: my secret phrase, x: 1}'),
        '{password: [REDACTED], x: 1}',
      );
    });

    test('redacts non-string JSON values', () {
      expect(
        redactor.redactText('{"password": 123456, "n": 1}'),
        '{"password": [REDACTED], "n": 1}',
      );
      expect(
        redactor.redactText('{"token": ["a","b"]}'),
        '{"token": [REDACTED]}',
      );
      expect(
        redactor.redactText('{"authorization": {"x": 1}}'),
        '{"authorization": [REDACTED]}',
      );
    });

    test('redacts escaped JSON inside a string', () {
      final out = redactor.redactText(r'{\"password\":\"x\"}');
      expect(out, isNot(contains('"x')));
      expect(out, r'{\"password\":\"[REDACTED]\"}');
    });

    test('redacts single-quoted pairs', () {
      expect(
        redactor.redactText("'password': 'x'"),
        "'password': [REDACTED]",
      );
    });

    test('redacts URL userinfo', () {
      final out = redactor.redactText('https://user:pass@host/x');
      expect(out, isNot(contains('pass')));
      expect(out, 'https://[REDACTED]@host/x');
    });

    test('leaves prose that starts with basic alone', () {
      expect(redactor.redactText('basic settings'), 'basic settings');
    });
  });

  group('redactValue', () {
    test('deep-copies maps and lists, redacting sensitive keys', () {
      final input = {
        'user': {'email': 'a@b.c', 'password': 'hunter2'},
        'items': [
          {'token': 't-1', 'name': 'x'},
        ],
        1: 'numeric key',
      };
      final out = redactor.redactValue(input)! as Map<String, Object?>;
      expect(out['user'], {'email': 'a@b.c', 'password': '[REDACTED]'});
      expect(out['items'], [
        {'token': '[REDACTED]', 'name': 'x'},
      ]);
      expect(out['1'], 'numeric key');
      expect(
        (input['user']! as Map)['password'],
        'hunter2',
        reason: 'input untouched',
      );
    });

    test('runs text scrubbing on string values and objects', () {
      expect(
        redactor.redactValue(['Bearer secret-1']),
        ['Bearer [REDACTED]'],
      );
      expect(
        redactor.redactValue(Uri.parse('https://x.test/?token=abc')),
        'https://x.test/?token=[REDACTED]',
      );
    });

    test('redacts list-valued header maps under sensitive keys', () {
      final out = redactor.redactValue({
        'headers': {
          'authorization': ['Bearer abc'],
        },
      });
      expect(out, {
        'headers': {'authorization': '[REDACTED]'},
      });
      expect(out.toString(), isNot(contains('abc')));
    });

    test('keeps primitives and formats dates', () {
      expect(redactor.redactValue(null), isNull);
      expect(redactor.redactValue(3), 3);
      expect(redactor.redactValue(true), isTrue);
      expect(
        redactor.redactValue(DateTime.utc(2026, 12, 2)),
        '2026-12-02T00:00:00.000Z',
      );
    });

    test('marks cycles and truncates deep nesting', () {
      final cyclic = <String, Object?>{'name': 'a'};
      cyclic['self'] = cyclic;
      final out = redactor.redactValue(cyclic)! as Map<String, Object?>;
      expect(out['self'], '[Circular]');

      Object? nested = 'leaf';
      for (var i = 0; i < 20; i++) {
        nested = {'n': nested};
      }
      expect(redactor.redactValue(nested).toString(), contains('[Truncated]'));
    });

    test('caps huge or infinite iterables', () {
      final out = redactor.redactValue(Iterable<int>.generate(1 << 30))!;
      expect((out as List).length, 1000);
    });

    test('never throws on hostile input', () {
      expect(redactor.redactValue(_ThrowingToString()), '[unredactable]');
      expect(
        redactor.redactValue({'a': _ThrowingToString()}),
        {'a': '[unredactable]'},
      );
      expect(
        redactor.redactValue({_ThrowingToString(): 1}),
        '[unredactable]',
      );
    });
  });
}
