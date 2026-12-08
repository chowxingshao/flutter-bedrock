import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_repository_impl.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockBackend backend;
  late MockDioAdapter adapter;
  late VersionPolicyRepositoryImpl repository;

  setUp(() {
    backend = MockBackend();
    adapter = MockDioAdapter(backend);
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = adapter;
    repository = VersionPolicyRepositoryImpl(BaseApi(dio), platform: 'android');
  });

  test('normal scenario: current policy', () async {
    final result = await repository.fetch();
    final policy = (result as Success<VersionPolicy>).value;
    expect(policy.minimum, const AppVersion(0, 0, 0));
    expect(policy.maintenance, isFalse);
    expect(policy.storeUrl, isNull);
  });

  test('each demo scenario maps to its policy', () async {
    backend.gateScenario = GateScenario.forceUpdate;
    var policy = (await repository.fetch() as Success<VersionPolicy>).value;
    expect(policy.minimum, const AppVersion(999, 0, 0));

    backend.gateScenario = GateScenario.updateAvailable;
    policy = (await repository.fetch() as Success<VersionPolicy>).value;
    expect(policy.minimum, const AppVersion(0, 0, 0));
    expect(policy.recommended, const AppVersion(999, 0, 0));

    backend.gateScenario = GateScenario.maintenance;
    policy = (await repository.fetch() as Success<VersionPolicy>).value;
    expect(policy.maintenance, isTrue);
  });

  test('a transport failure is a Failure, not a throw', () async {
    adapter.scenario = MockScenario.serverError;
    final result = await repository.fetch();
    expect(result, isA<Failure<VersionPolicy>>());
    expect((result as Failure).error, isA<ServerException>());
  });

  test('the route is public even when the backend requires auth', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend(requireAuth: true));
    final result = await VersionPolicyRepositoryImpl(
      BaseApi(dio),
      platform: 'ios',
    ).fetch();
    expect(result, isA<Success<VersionPolicy>>());
  });
}
