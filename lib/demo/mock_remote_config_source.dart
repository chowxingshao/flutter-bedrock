import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// Mock mode only: reads `GET /app/config` from the demo backend, so the
/// remote-config fetch path runs without a real service. Public: it sends no
/// access token and never triggers a session refresh.
class MockRemoteConfigSource implements RemoteConfigSource {
  MockRemoteConfigSource(this._api);

  static const path = '/app/config';

  final BaseApi _api;

  @override
  Future<Map<String, Object?>> fetch() async {
    final result = await _api.get<Json>(
      path,
      headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
      parser: (json) => json,
    );
    return switch (result) {
      Success(:final value) => value,
      Failure(:final error) => throw error,
    };
  }
}
