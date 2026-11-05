import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';

/// One destination in an [AppBottomNavigationBar] — an [AppIcon] glyph over a
/// [label], with an optional count badge (e.g. unread items).
class AppBottomNavItem {
  const AppBottomNavItem({
    required this.icon,
    required this.label,
    this.badgeCount,
  });

  final AppIconData icon;
  final String label;

  /// A count badge overlaid on the item (e.g. unread notifications).
  final int? badgeCount;
}

/// The app's bottom navigation — a thin, themeable wrapper over Flutter's
/// built-in [NavigationBar].
///
/// This template ships **no custom nav** (no raised center action, no
/// drawer) — just enough to drive a [StatefulShellRoute] with a couple of
/// tabs. All styling (colors, elevation, label visibility) comes from
/// `AppNavigationTheme.navigationBar`, already wired into `AppTheme`; swap
/// this widget out (or add a custom one) if you need something more bespoke,
/// e.g. a hand-rolled bar with a raised center action.
class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    super.key,
  });

  final List<AppBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onSelect,
      destinations: [for (final item in items) _destination(item)],
    );
  }

  NavigationDestination _destination(AppBottomNavItem item) {
    final count = item.badgeCount ?? 0;
    final Widget icon = AppIcon(item.icon);
    return NavigationDestination(
      icon: count > 0 ? AppBadge.count(count).wrap(icon) : icon,
      label: item.label,
    );
  }
}
