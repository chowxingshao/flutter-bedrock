import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';

/// Where the version policy comes from. The template fetches it from its own
/// endpoint; a remote-config source can implement the same interface.
// ignore: one_member_abstracts
abstract interface class VersionPolicyRepository {
  FutureResult<VersionPolicy> fetch();
}
