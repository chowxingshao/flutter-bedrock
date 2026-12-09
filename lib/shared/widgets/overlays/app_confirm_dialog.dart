import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';

/// Shows a standard confirm/cancel dialog and resolves to `true` only if the
/// user confirms (dismissing returns `false`).
///
/// ```dart
/// if (await showAppConfirmDialog(
///   context,
///   title: l10n.logout,
///   message: l10n.settingsLogoutConfirm,
///   destructive: true,
/// )) {
///   // proceed
/// }
/// ```
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  if (destructive) AppHaptics.warning();
  final confirmed = await showDialog<bool>(
    context: context,
    useSafeArea: false,
    animationStyle: AppDialogMotion.of(context),
    builder: (_) => AppConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
  return confirmed ?? false;
}

/// The dialog shown by [showAppConfirmDialog]. Usually invoked via that helper
/// rather than directly. Renders through [AppDialogLayout] so it matches the
/// rest of the app's dialogs.
///
/// One full-width confirm button; the corner close (from [AppDialogLayout])
/// pops with no result, which [showAppConfirmDialog] normalises to `false`.
/// The close button is the only way to cancel: tapping the barrier does not
/// dismiss the dialog.
class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog({
    required this.title,
    required this.message,
    this.confirmLabel,
    this.destructive = false,
    super.key,
  });

  final String title;
  final String message;
  final String? confirmLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AppDialogLayout(
      title: title,
      message: message,
      icon: destructive ? AppIcons.warning : AppIcons.help,
      tone: destructive ? AppTone.error : AppTone.primary,
      actions: AppButton(
        label: confirmLabel ?? l10n.actionConfirm,
        tone: destructive ? AppTone.error : AppTone.primary,
        onPressed: () => Navigator.of(context).pop(true),
      ),
    );
  }
}
