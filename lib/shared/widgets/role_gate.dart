import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Renders [child] only when the current user satisfies a predicate;
/// otherwise renders [fallback] (nothing by default).
///
/// This template makes **no assumption about what role values exist** —
/// [CurrentUser.roles] is an open string set you populate from your own
/// backend. Two ways to use this:
///
/// ```dart
/// // Arbitrary predicate over the whole CurrentUser (including a null user):
/// RoleGate.when(
///   allow: (user) => user != null && user.roles.contains('admin'),
///   child: const AdminOnlyButton(),
/// )
///
/// // Shorthand for "must have this one role":
/// RoleGate.role('admin', child: const AdminOnlyButton())
/// ```
///
/// This is a UX affordance, not a security boundary — your backend must still
/// enforce every policy server-side (a hidden action called anyway should be
/// rejected there).
class RoleGate extends ConsumerWidget {
  const RoleGate.when({
    required this.allow,
    required this.child,
    this.fallback = const SizedBox.shrink(),
    super.key,
  });

  /// Shorthand for gating on a single required role.
  RoleGate.role(
    String role, {
    required this.child,
    this.fallback = const SizedBox.shrink(),
    super.key,
  }) : allow = ((user) => user != null && user.roles.contains(role));

  final bool Function(CurrentUser? user) allow;
  final Widget child;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return allow(user) ? child : fallback;
  }
}
