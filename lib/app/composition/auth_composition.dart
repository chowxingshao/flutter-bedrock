import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/features/auth/data/demo_auth_repository.dart';

/// Builds the auth repository when auth is enabled, registers it as the
/// session refresher (before [restoreSession] runs, so an access token that
/// expired while the app was closed is renewed during restore) and restores
/// the stored session.
///
/// Returns `null` with auth disabled: nothing is constructed or registered,
/// and a 401 reaches callers as before. Pass the result to
/// `authRepositoryProvider.overrideWithValue` so the app uses this instance.
Future<DemoAuthRepository?> composeAuth({
  required bool authEnabled,
  required bool restoreSession,
  required BaseApi api,
  required SessionManager session,
  required SessionRefreshBridge bridge,
}) async {
  if (!authEnabled) return null;
  final repository = DemoAuthRepository(api, session);
  bridge.register(repository);
  if (restoreSession) await repository.restore();
  return repository;
}
