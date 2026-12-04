import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fills in the signed-in user after a cold start that could not reach the
/// server (the session was kept, the user is unknown).
class AuthUserLoader {
  AuthUserLoader({
    required SessionManager session,
    required AuthRepository repository,
  }) : _session = session,
       _repository = repository;

  final SessionManager _session;
  final AuthRepository _repository;
  bool _loading = false;

  /// Loads the user once if the session is valid and the user is unknown.
  Future<void> maybeLoad() async {
    if (_loading || !_session.isAuthenticated || _session.currentUser != null) {
      return;
    }
    _loading = true;
    try {
      await _repository.loadCurrentUser();
    } finally {
      _loading = false;
    }
  }
}

/// Runs [AuthUserLoader.maybeLoad] when the connection returns and when the
/// app resumes. Watched by the app root only while auth is enabled.
final authUserLoaderProvider = Provider<AuthUserLoader>((ref) {
  final loader = AuthUserLoader(
    session: ref.watch(sessionManagerProvider),
    repository: ref.watch(authRepositoryProvider),
  );
  ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
    if (previous?.value == false && next.value == true) {
      unawaited(loader.maybeLoad());
    }
  });
  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(loader.maybeLoad()),
  );
  ref.onDispose(lifecycle.dispose);
  return loader;
});
