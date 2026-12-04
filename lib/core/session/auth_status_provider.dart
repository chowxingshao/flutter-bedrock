import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The session's [AuthStatus], rebuilding watchers whenever it changes.
///
/// Use this, not `currentUserProvider != null`, to decide whether the user is
/// signed in: the user can be unknown while the session is valid (offline
/// cold start).
final authStatusProvider = Provider<AuthStatus>((ref) {
  final session = ref.watch(sessionManagerProvider);
  void listener() => ref.invalidateSelf();
  session.addListener(listener);
  ref.onDispose(() => session.removeListener(listener));
  return session.status;
});
