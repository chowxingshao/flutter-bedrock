import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_motion.dart';

/// The update-available prompt as a dialog route, pushed by the caller onto
/// the navigator that owns [context]. It completes with `true` for Update;
/// Later, the corner close and back complete with `false` or `null`. Keeping
/// the route lets the caller remove exactly this prompt
/// (`NavigatorState.removeRoute`) without popping a page above it.
DialogRoute<bool> updatePromptRoute(
  BuildContext context, {
  required bool hasStore,
}) {
  return DialogRoute<bool>(
    context: context,
    builder: (_) => UpdatePromptDialog(hasStore: hasStore),
    // As `showDialog` would: the dialog theme's barrier (AppDialogTheme).
    barrierColor:
        DialogTheme.of(context).barrierColor ?? context.appColors.barrier,
    useSafeArea: false,
    themes: InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    ),
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    animationStyle: AppDialogMotion.of(context),
  );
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
