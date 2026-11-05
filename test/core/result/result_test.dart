import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Result', () {
    const value = 42;
    const error = NetworkException('offline');

    test('Success exposes its value and flags', () {
      const result = Result<int>.success(value);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.valueOrNull, value);
      expect(result.errorOrNull, isNull);
    });

    test('Failure exposes its error and flags', () {
      const result = Result<int>.failure(error);

      expect(result.isFailure, isTrue);
      expect(result.isSuccess, isFalse);
      expect(result.errorOrNull, error);
      expect(result.valueOrNull, isNull);
    });

    test('when() routes to the correct branch', () {
      const success = Result<int>.success(value);
      const failure = Result<int>.failure(error);

      expect(success.when(success: (v) => v * 2, failure: (_) => -1), 84);
      expect(failure.when(success: (v) => v * 2, failure: (_) => -1), -1);
    });

    test('map() transforms success and preserves failure', () {
      expect(
        const Result<int>.success(value).map((v) => 'n=$v').valueOrNull,
        'n=42',
      );
      expect(
        const Result<int>.failure(error).map((v) => 'n=$v').errorOrNull,
        error,
      );
    });

    test('getOrElse() falls back on failure', () {
      expect(const Result<int>.success(value).getOrElse((_) => 0), value);
      expect(const Result<int>.failure(error).getOrElse((_) => 0), 0);
    });
  });
}
