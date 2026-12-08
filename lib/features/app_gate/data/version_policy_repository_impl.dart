import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';

/// `GET /app/version-policy?platform=android|ios` (docs/app-gates.md). Public:
/// it sends no access token and never triggers a session refresh.
class VersionPolicyRepositoryImpl implements VersionPolicyRepository {
  VersionPolicyRepositoryImpl(this._api, {required this.platform});

  static const path = '/app/version-policy';

  final BaseApi _api;

  /// `android` or `ios`.
  final String platform;

  @override
  FutureResult<VersionPolicy> fetch() => _api.get(
    path,
    queryParameters: {'platform': platform},
    headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
    parser: VersionPolicy.fromJson,
  );
}
