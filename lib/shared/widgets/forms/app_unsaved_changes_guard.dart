import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';

/// Asks before leaving a form with unsaved edits (app-bar back, Android back,
/// iOS swipe-back). While [busy] (saving), leaving is blocked without a
/// prompt.
///
/// After a successful save, leave with `context.pop()` / `Navigator.pop`:
/// those close the route without consulting this guard. A `context.go()`
/// that replaces the whole stack (an incoming deep link, a sign-out
/// redirect) is not intercepted (docs/state-and-navigation.md).
class AppUnsavedChangesGuard extends StatelessWidget {
  const AppUnsavedChangesGuard({
    required this.dirty,
    required this.child,
    this.busy = false,
    super.key,
  });

  final bool dirty;
  final bool busy;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty && !busy,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || busy || !dirty) return;
      final l10n = context.l10n;
      final navigator = Navigator.of(context);
      final discard = await showAppConfirmDialog(
        context,
        title: l10n.unsavedChangesTitle,
        message: l10n.unsavedChangesMessage,
        confirmLabel: l10n.unsavedChangesDiscard,
        destructive: true,
      );
      if (discard && context.mounted) navigator.pop();
    },
    child: child,
  );
}
