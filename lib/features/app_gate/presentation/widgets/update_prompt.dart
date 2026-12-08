import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';

/// Shows the update-available prompt. `true` means Update; Later, the corner
/// close and back all mean `false`.
Future<bool> showUpdatePrompt(
  BuildContext context, {
  required bool hasStore,
}) async {
  final update = await showDialog<bool>(
    context: context,
    useSafeArea: false,
    animationStyle: AppDialogMotion.style,
    builder: (_) => UpdatePromptDialog(hasStore: hasStore),
  );
  return update ?? false;
}

class UpdatePromptDialog extends StatelessWidget {
  const UpdatePromptDialog({required this.hasStore, super.key});

  final bool hasStore;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final later = AppButton(
      label: l.appGateLater,
      variant: hasStore ? AppButtonVariant.outlined : AppButtonVariant.filled,
      onPressed: () => Navigator.of(context).pop(false),
    );
    return AppDialogLayout(
      title: l.appGateUpdateAvailableTitle,
      message: hasStore
          ? l.appGateUpdateAvailableMessage
          : l.appGateUpdateAvailableNoStore,
      icon: AppIcons.download,
      actions: hasStore
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  label: l.appGateUpdate,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: AppSpacing.sm),
                later,
              ],
            )
          : later,
    );
  }
}
