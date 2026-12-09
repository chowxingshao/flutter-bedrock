import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';

/// Shows [builder] as a centred dialog with `useSafeArea: false` (the dialog's
/// own [AppDialogLayout] already gets its insets from
/// `DialogThemeData.insetPadding`, and a safe-area inset would leave the
/// status/nav bar unblurred). Use for [AppCustomDialog] and any widget built on
/// it, rather than calling `showDialog` directly.
Future<T?> showAppCustomDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showDialog<T>(
    context: context,
    useSafeArea: false,
    animationStyle: AppDialogMotion.of(context),
    builder: builder,
  );
}

/// A dialog with arbitrary [content] (e.g. a form field) between the title and
/// a single full-width confirm button, rendered through [AppDialogLayout] so
/// it matches the app's other dialogs.
///
/// The corner close (from [AppDialogLayout]) pops with no result; confirm
/// runs [onConfirm] (which typically pops the collected value). Use this for
/// anything richer than the plain confirm covered by `showAppConfirmDialog`.
class AppCustomDialog extends StatelessWidget {
  const AppCustomDialog({
    required this.title,
    required this.content,
    this.onConfirm,
    this.message,
    this.icon,
    this.tone = AppTone.primary,
    this.confirmLabel,
    this.confirmEnabled = true,
    this.tertiaryLabel,
    this.onTertiary,
    super.key,
  });

  final String title;

  /// The dialog's body — placed between the message and the action row.
  final Widget content;

  /// Called when confirm is tapped; usually pops a value. Disable via
  /// [confirmEnabled].
  final VoidCallback? onConfirm;

  final String? message;
  final AppIconData? icon;
  final AppTone tone;
  final String? confirmLabel;
  final bool confirmEnabled;

  /// An optional low-emphasis third action below the confirm button, rendered
  /// as a borderless text link in the error colour for a destructive option
  /// (e.g. "Remove"). Shown only when both [tertiaryLabel] and [onTertiary]
  /// are set.
  final String? tertiaryLabel;
  final VoidCallback? onTertiary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppDialogLayout(
      title: title,
      message: message,
      icon: icon,
      tone: tone,
      actions: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: confirmLabel ?? l10n.actionConfirm,
            onPressed: confirmEnabled ? onConfirm : null,
          ),
          if (tertiaryLabel != null && onTertiary != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              variant: AppButtonVariant.text,
              tone: AppTone.error,
              label: tertiaryLabel,
              onPressed: onTertiary,
            ),
          ],
        ],
      ),
    );
  }
}
