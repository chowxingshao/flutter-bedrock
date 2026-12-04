import 'package:dio/dio.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'injected failures stay in process and cancelled writes do not mutate',
    () async {
      final backend = MockBackend();
      final adapter = MockDioAdapter(
        backend,
        latency: const Duration(milliseconds: 50),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
        ..httpClientAdapter = adapter;
      final token = CancelToken();
      final pending = dio.post<dynamic>(
        '/items',
        data: {'name': 'Cancelled item'},
        cancelToken: token,
      );
      final assertion = expectLater(
        pending,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      token.cancel();
      await assertion;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final list = await backend.handle(method: 'GET', path: '/items');
      expect((list.body! as Map<String, dynamic>)['total'], 3);
      adapter.scenario = MockScenario.serverError;
      await expectLater(
        dio.get<dynamic>('/items'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'status',
            500,
          ),
        ),
      );
    },
  );

  test('the offline scenario fails like a dropped connection', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(
        MockBackend(),
        scenario: MockScenario.offline,
      );
    await expectLater(
      dio.get<Object?>('/items'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
  });
}
