import 'package:flutter/material.dart';

class AppFloatingActionButton extends StatelessWidget {
  const AppFloatingActionButton({
    required this.child,
    required this.onPressed,
    required this.tooltip,
    this.heroTag,
    super.key,
  });
  final Widget child;
  final VoidCallback? onPressed;
  final String tooltip;
  final Object? heroTag;
  @override
  Widget build(BuildContext context) => FloatingActionButton(
    heroTag: heroTag,
    onPressed: onPressed,
    tooltip: tooltip,
    child: child,
  );
}
