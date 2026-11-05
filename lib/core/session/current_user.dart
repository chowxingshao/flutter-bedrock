import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app-side session identity — deliberately minimal and backend-agnostic.
///
/// This is **not** a backend DTO: it's what the rest of the app (nav, role
/// gating, settings) reads once you've mapped your backend's user payload
/// into it (typically in your auth repository, after login/refresh/"me").
/// [roles] is an **open string set** — this template assumes nothing about
/// what role values exist; define your own and check them via [RoleGate].
class CurrentUser {
  const CurrentUser({
    required this.id,
    required this.displayName,
    this.email,
    this.roles = const {},
  });

  final String id;
  final String displayName;
  final String? email;
  final Set<String> roles;

  @override
  String toString() =>
      'CurrentUser(id: $id, displayName: $displayName, roles: $roles)';
}

/// The signed-in user, or `null` when signed out / not yet known.
///
/// Bridges [SessionManager] (a plain [ChangeNotifier], not itself part of the
/// Riverpod graph) into a provider that rebuilds its watchers whenever the
/// session changes — mirroring how `goRouterProvider`'s `refreshListenable`
/// reacts to the same notifier.
final currentUserProvider = Provider<CurrentUser?>((ref) {
  final session = ref.watch(sessionManagerProvider);
  void listener() => ref.invalidateSelf();
  session.addListener(listener);
  ref.onDispose(() => session.removeListener(listener));
  return session.currentUser;
});
