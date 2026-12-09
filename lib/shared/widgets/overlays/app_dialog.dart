import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_modal_blur.dart';

/// The shared visual shell for the app's centred dialogs (Figma redesign): an
/// icon badge overhanging the top edge, a corner close button, a centred
/// title and message, then the action area. Both [AppConfirmDialog] and
/// [AppCustomDialog] render through this so every dialog looks the same.
class AppDialogLayout extends StatelessWidget {
  const AppDialogLayout({
    required this.title,
    required this.message,
    required this.actions,
    this.icon,
    this.tone = AppTone.primary,
    super.key,
  });

  final String title;

  /// Optional supporting text below the title. Omit for dialogs whose body is
  /// the action area itself (e.g. a selection list).
  final String? message;

  /// The action area (already laid out, e.g. a row of buttons).
  final Widget actions;
  final AppIconData? icon;
  final AppTone tone;

  /// The badge's diameter (Figma spec — matches [AppEmptyState]'s badge).
  static const double _badgeDiameter = AppIconSize.xxl;

  /// How far the badge rides above the card. Half its own diameter, so it
  /// straddles the top edge evenly. `AppSpacing.lg` (the theme's dialog
  /// `insetPadding` vertical) leaves exactly enough room above the dialog.
  static const double _overhang = _badgeDiameter / 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;
    final accent = tone.resolve(colors).color;
    final hasIcon = icon != null;

    final routeAnimation = ModalRoute.of(context)?.animation;
    final scale = routeAnimation == null || context.reduceMotion
        ? const AlwaysStoppedAnimation<double>(1)
        : Tween<double>(begin: AppScale.dialogIn, end: 1).animate(
            CurvedAnimation(
              parent: routeAnimation,
              curve: AppCurve.enter,
              reverseCurve: AppCurve.exit,
            ),
          );

    return AppModalBlur(
      child: ScaleTransition(
        scale: scale,
        alignment: Alignment.topCenter,
        child: Dialog(
          clipBehavior: Clip.none,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg + (hasIcon ? _overhang : 0),
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: text.titleLarge,
                    ),
                    if (message != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        message!,
                        textAlign: TextAlign.center,
                        style: text.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    actions,
                  ],
                ),
              ),
              if (hasIcon)
                Positioned(
                  top: -_overhang,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: AppIconWithContainer(
                      icon: AppIcon(icon!, color: accent),
                      // Opaque (not just accent-tinted) so the badge's upper
                      // half reads as a solid token sitting on the card rather
                      // than a hole in the blurred backdrop behind it.
                      background: Color.alphaBlend(
                        accent.withValues(alpha: 0.12),
                        colors.surface,
                      ),
                      borderColor: colors.surface,
                      borderWidth: AppBorderWidth.thick,
                      size: AppSize.large,
                    ),
                  ),
                ),
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: AppIconButton(
                  icon: AppIcons.close,
                  variant: AppButtonVariant.text,
                  tooltip: context.l10n.actionClose,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
