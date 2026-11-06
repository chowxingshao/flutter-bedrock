import 'package:flutter/material.dart';

/// Retains native long-press, keyboard and accessibility tooltip behavior.
class AppTooltip extends StatelessWidget {
  const AppTooltip({required this.message, required this.child, super.key});
  final String message;
  final Widget child;
  @override
  Widget build(BuildContext context) => Tooltip(message: message, child: child);
}
