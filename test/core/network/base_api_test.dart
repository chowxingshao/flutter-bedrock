import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio dio;
  late BaseApi api;

  setUp(() {
    dio = _MockDio();
    api = BaseApi(dio);
  });

  Response<dynamic> response(dynamic data, {int status = 200}) => Response(
    requestOptions: RequestOptions(path: '/x'),
    statusCode: status,
    data: data,
  );

  group('BaseApi.get', () {
    test('parses a JSON object into a model on success', () async {
      when(
        () => dio.get<dynamic>(
          any(),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => response({'id': 1, 'name': 'Ada'}));

      final result = await api.get<String>(
        '/users/1',
        parser: (json) => json['name'] as String,
      );

      expect(result, isA<Success<String>>());
      expect(result.valueOrNull, 'Ada');
    });

    test('returns a typed Failure when Dio throws', () async {
      when(
        () => dio.get<dynamic>(
          any(),
          queryParameters: any(named: 'queryParameters'),
          options: any(named: 'options'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.connectionError,
        ),
      );

      final result = await api.get<String>(
        '/users/1',
        parser: (json) => json['name'] as String,
      );

      expect(result, isA<Failure<String>>());
      expect(result.errorOrNull, isA<NetworkException>());
    });

    test(
      'reuses a typed AppException already set on DioException.error',
      () async {
        when(
          () => dio.get<dynamic>(
            any(),
            queryParameters: any(named: 'queryParameters'),
            options: any(named: 'options'),
          ),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: '/x'),
            error: const UnauthorizedException('nope'),
          ),
        );

        final result = await api.get<String>(
          '/x',
          parser: (json) => '',
        );

        expect(result.errorOrNull, isA<UnauthorizedException>());
      },
    );
  });

  test('skipRefresh is a header the refresh interceptor consumes', () {
    expect(BaseApi.skipRefresh, {'x-skip-refresh': 'true'});
  });
}
