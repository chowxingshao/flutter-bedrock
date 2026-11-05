import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';

/// Wraps [child] so that a back gesture/button on a root screen (nothing left
/// to pop) doesn't immediately leave the app: the first back shows a "swipe
/// again to close" hint, and a second back within [window] exits.
///
/// This is an Android convention; on iOS the system back gesture only pops
/// in-app routes and `SystemNavigator.pop` is a no-op, so it's effectively
/// Android-only behaviour.
class AppDoubleBackToExit extends StatefulWidget {
  const AppDoubleBackToExit({
    required this.child,
    this.window = const Duration(seconds: 2),
    super.key,
  });

  final Widget child;

  /// How long the second back press is treated as "confirm exit".
  final Duration window;

  @override
  State<AppDoubleBackToExit> createState() => _AppDoubleBackToExitState();
}

class _AppDoubleBackToExitState extends State<AppDoubleBackToExit> {
  DateTime? _lastBackAt;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Always intercept: this wraps a root screen, so the system back should
      // never pop it directly — we decide whether to hint or exit.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final now = DateTime.now();
        final confirmed =
            _lastBackAt != null &&
            now.difference(_lastBackAt!) <= widget.window;
        if (confirmed) {
          SystemNavigator.pop();
          return;
        }
        _lastBackAt = now;
        context.showSnackBar(context.l10n.exitAppPrompt);
      },
      child: widget.child,
    );
  }
}
