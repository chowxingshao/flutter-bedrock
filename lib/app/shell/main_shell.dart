import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/shell/tab_reentry.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/app_double_back_to_exit.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_bottom_navigation_bar/app_bottom_navigation_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The authenticated app shell: hosts the bottom-nav tabs (Home, Settings) in
/// an indexed stack so each tab keeps its own state and navigation history.
/// Routes pushed over this shell (the Items form and generated feature
/// screens) cover the bottom bar.
///
/// This is intentionally minimal — no drawer, no raised center action, no
/// hide-on-scroll behaviour. Swap in your own nav (or a per-`AppScaffold`
/// nav) if you need something more bespoke; see
/// `shared/widgets/layouts/app_bottom_navigation_bar/app_bottom_navigation_bar.dart`.
class MainShell extends ConsumerWidget {
  const MainShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return AppDoubleBackToExit(
      // A raw Scaffold, not AppScaffold: this is the shell itself (bottom-nav
      // host for every tab), not a feature screen — AppScaffold is built for
      // the latter and is used inside each tab instead.
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          onSelect: (index) {
            // Bump the branch's re-entry tick so its root screen can refresh
            // on becoming visible again (tabs are kept alive).
            ref.read(tabReentryProvider(index).notifier).entered();
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          items: [
            AppBottomNavItem(icon: AppIcons.home, label: l10n.itemsTitle),
            AppBottomNavItem(icon: AppIcons.settings, label: l10n.tabSettings),
          ],
        ),
      ),
    );
  }
}
