import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockBackend backend;
  late MockDioAdapter adapter;
  late MockRemoteConfigSource source;

  setUp(() {
    backend = MockBackend();
    adapter = MockDioAdapter(backend);
    source = MockRemoteConfigSource(
      BaseApi(
        Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
          ..httpClientAdapter = adapter,
      ),
    );
  });

  test('reads the demo backend values', () async {
    expect(await source.fetch(), {'items_create_enabled': true});
    backend.remoteConfig['items_create_enabled'] = false;
    expect(await source.fetch(), {'items_create_enabled': false});
  });

  test('an unreachable backend throws', () async {
    adapter.scenario = MockScenario.offline;
    await expectLater(source.fetch(), throwsA(isA<AppException>()));
  });
}
