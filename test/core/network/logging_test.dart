import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/interceptors/logging_interceptor.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

void main() {
  test('network logs never include credentials or session tokens', () async {
    final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    dio.interceptors.add(
      buildLoggingInterceptor(talker: talker, enabled: true),
    );
    await dio.post<dynamic>(
      '/auth/login',
      data: {'email': 'admin@example.com', 'password': 'demo1234'},
    );
    final text = talker.history
        .map((entry) => entry.generateTextMessage())
        .join();
    expect(text, isNot(contains('demo1234')));
    expect(text, isNot(contains('demo-admin')));
    expect(text, contains('/auth/login'));
  });
}
