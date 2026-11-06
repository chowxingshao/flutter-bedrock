import 'package:flutter/material.dart';

class AppExpansionTile extends StatelessWidget {
  const AppExpansionTile({
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.enabled = true,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    leading: leading,
    initiallyExpanded: initiallyExpanded,
    onExpansionChanged: onExpansionChanged,
    enabled: enabled,
    children: children,
  );
}
