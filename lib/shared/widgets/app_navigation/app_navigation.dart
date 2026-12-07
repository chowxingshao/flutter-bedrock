import 'package:flutter/material.dart';

@immutable
class AppNavigationDestination {
  const AppNavigationDestination({
    required this.label,
    required this.icon,
    this.selectedIcon,
  });
  final String label;
  final Widget icon;
  final Widget? selectedIcon;
}

class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });
  final List<AppNavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    destinations: [
      for (final item in destinations)
        NavigationDestination(
          icon: item.icon,
          selectedIcon: item.selectedIcon,
          label: item.label,
        ),
    ],
  );
}

class AppNavigationRail extends StatelessWidget {
  const AppNavigationRail({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.extended = false,
    super.key,
  });
  final List<AppNavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool extended;
  @override
  Widget build(BuildContext context) => NavigationRail(
    extended: extended,
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    destinations: [
      for (final item in destinations)
        NavigationRailDestination(
          icon: item.icon,
          selectedIcon: item.selectedIcon,
          label: Text(item.label),
        ),
    ],
  );
}

class AppNavigationDrawer extends StatelessWidget {
  const AppNavigationDrawer({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });
  final List<AppNavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => NavigationDrawer(
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    children: [
      for (final item in destinations)
        NavigationDrawerDestination(
          icon: item.icon,
          selectedIcon: item.selectedIcon,
          // Flexible so a long label (or large text) ellipsizes inside the
          // drawer's tile instead of overflowing its row.
          label: Flexible(
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
    ],
  );
}
