import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';

/// Asks before leaving a form with unsaved edits (app-bar back, Android back,
/// iOS swipe-back). While [busy] (saving), leaving is blocked without a
/// prompt.
///
/// On Discard it calls [onDiscard] when given, else pops the route when there
/// is one beneath it, else does nothing. A page opened by a deep link has
/// nothing beneath it, so pass [onDiscard] to choose where Discard goes (the
/// app passes `() => context.popOrGoHome()`).
///
/// After a successful save, leave with `context.pop()` / `Navigator.pop` (or
/// the app's `context.popOrGoHome()`): those close the route without
/// consulting this guard. A `context.go()` that replaces the whole stack (an
/// incoming deep link, a sign-out redirect) is not intercepted
/// (docs/state-and-navigation.md).
class AppUnsavedChangesGuard extends StatelessWidget {
  const AppUnsavedChangesGuard({
    required this.dirty,
    required this.child,
    this.busy = false,
    this.onDiscard,
    super.key,
  });

  final bool dirty;
  final bool busy;
  final Widget child;

  /// Leaves the page after the user chooses Discard. When null, the route is
  /// popped if it can pop.
  final VoidCallback? onDiscard;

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
      if (!discard || !context.mounted) return;
      if (onDiscard != null) {
        onDiscard!();
      } else if (navigator.canPop()) {
        navigator.pop();
      }
    },
    child: child,
  );
}
