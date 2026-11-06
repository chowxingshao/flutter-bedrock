import 'package:flutter/material.dart';

class AppBanner extends StatelessWidget {
  const AppBanner({
    required this.message,
    required this.actions,
    this.leading,
    super.key,
  });
  final String message;
  final List<Widget> actions;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => MaterialBanner(
    content: Text(message),
    actions: actions,
    leading: leading,
  );
}
