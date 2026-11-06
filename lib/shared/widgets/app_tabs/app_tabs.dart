import 'package:flutter/material.dart';

@immutable
class AppTab {
  const AppTab({required this.label, required this.child, this.icon});
  final String label;
  final Widget child;
  final Widget? icon;
}

/// A native tab controller, strip and content region. Place in bounded height.
class AppTabs extends StatelessWidget {
  const AppTabs({
    required this.tabs,
    this.initialIndex = 0,
    this.isScrollable = false,
    super.key,
  });
  final List<AppTab> tabs;
  final int initialIndex;
  final bool isScrollable;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    initialIndex: initialIndex,
    child: Column(
      children: [
        TabBar(
          isScrollable: isScrollable,
          tabs: [for (final tab in tabs) Tab(text: tab.label, icon: tab.icon)],
        ),
        Expanded(
          child: TabBarView(children: [for (final tab in tabs) tab.child]),
        ),
      ],
    ),
  );
}
