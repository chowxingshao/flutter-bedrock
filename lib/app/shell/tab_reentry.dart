import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tab_reentry.g.dart';

/// A per-branch "re-entry" tick that [MainShell] bumps ([entered]) each time a
/// bottom-nav tab is selected. A tab's root screen `ref.listen`s its own branch
/// index and refreshes its data whenever the tick changes.
///
/// This is needed because the shell keeps every tab alive in an indexed stack
/// ([StatefulShellRoute.indexedStack]), so a tab never rebuilds on its own when
/// you navigate back to it — meaning changes made on another tab (or a pushed
/// screen) wouldn't otherwise show. It's cheaper than invalidating everything
/// everywhere: the tick only fires on an actual tab tap, and each screen
/// refreshes only the providers it owns.
///
/// ```dart
/// // In a tab's root screen:
/// ref.listen(tabReentryProvider(ShellBranch.home), (_, _) {
///   ref..invalidate(fooProvider)..invalidate(barProvider);
/// });
/// ```
@riverpod
class TabReentry extends _$TabReentry {
  @override
  int build(int branch) => 0;

  /// Bumps the tick for this branch (called by the shell on tab select).
  void entered() => state++;
}

/// Bottom-nav branch indices — must match the `StatefulShellBranch` order in
/// `app_router.dart` and the items in `AppBottomNavigationBar`.
abstract final class ShellBranch {
  static const home = 0;
  static const settings = 1;
}
