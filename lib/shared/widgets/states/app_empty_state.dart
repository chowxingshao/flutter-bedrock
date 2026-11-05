import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_images.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_state_view.dart';

/// A friendly placeholder for "there's nothing here yet" situations
/// (empty lists, no results) — Figma `AppEmptyState` (`127:3`): a circular
/// icon badge, bold title, secondary message, and an optional action, on
/// [AppStateView]'s shared layout.
///
/// [icon] takes any [AppIconData] from the [AppIcons] or [AppImages] catalog
/// — defaults to [AppImages.empty] (the trash-can illustration). Pass null to
/// show no graphic.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.title,
    this.message,
    this.icon = AppImages.empty,
    this.action,
    this.tone,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  });

  final String title;
  final String? message;

  /// The badge's glyph or image. Set to null to show no graphic.
  final AppIconData? icon;

  final Widget? action;

  /// Icon-badge tone. `null` (default) uses the neutral surface fill Figma
  /// shows for the empty state; pass a tone for a colour-accented variant
  /// (e.g. [AppTone.info] for "no connection").
  final AppTone? tone;

  /// Icon-badge fill override; defaults to the colour resolved from [tone],
  /// or `appColors.surfaceContainer` when [tone] is also null.
  final Color? backgroundColor;

  /// Icon-badge glyph tint override; defaults to the colour resolved from
  /// [tone], or `appColors.textSecondary` when [tone] is also null. Has no
  /// effect on an [AppImageData] icon unless explicitly set — an illustration
  /// stays full-colour rather than flattening into a silhouette.
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final resolvedTone = tone?.resolve(colors);
    final iconValue = icon;

    Widget? graphic;
    if (iconValue != null) {
      final tint = iconValue is AppImageData
          ? foregroundColor
          : foregroundColor ?? resolvedTone?.color ?? colors.textSecondary;
      graphic = AppIconWithContainer(
        icon: AppIcon(iconValue, color: tint),
        background:
            backgroundColor ??
            resolvedTone?.container ??
            colors.surfaceContainer,
        // Figma spec: 32px icon inside the 64px badge.
        size: AppSize.large,
      );
    }

    return AppStateView(
      title: title,
      message: message,
      graphic: graphic,
      action: action,
    );
  }
}
