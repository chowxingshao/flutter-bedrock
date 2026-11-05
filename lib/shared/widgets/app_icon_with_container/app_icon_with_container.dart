import 'package:flutter_bedrock/shared/theme/enums/app_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_border_width.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container_style.dart';
import 'package:flutter/widgets.dart';

export 'package:flutter_bedrock/shared/theme/enums/app_size.dart';

/// An [AppIcon] wrapped in a decorated box — a tinted/outlined chip or
/// avatar-style tile.
///
/// Composes rather than duplicates: it takes a fully-configured [AppIcon] as its
/// single [icon] param, so every icon knob (glyph/image, colour, and even its
/// [AppIcon.badge]) is available for free — no re-declaring them here. This
/// widget only adds the container styling.
///
/// [size] resolves the container box and the icon glyph together from one
/// tier (Figma `size`) — mirrors [AppButtonStyle]/[AppChipStyle] — so they
/// always scale as one unit instead of needing to be hand-paired. Set an
/// explicit `size` on [icon] itself only to override the tier's glyph size
/// for a one-off case.
///
/// ```dart
/// AppIconWithContainer(
///   icon: AppIcon(AppIcons.leaveAnnual, color: colors.primary),
///   background: colors.primaryContainer,
/// )
/// AppIconWithContainer(
///   icon: const AppIcon(AppIcons.handbook),
///   shape: AppIconShape.rounded,
///   borderColor: colors.border,
///   size: AppSize.large,
/// )
/// ```
class AppIconWithContainer extends StatelessWidget {
  const AppIconWithContainer({
    required this.icon,
    this.background,
    this.borderColor,
    this.borderWidth = AppBorderWidth.regular,
    this.shape = AppIconShape.circle,
    this.radius,
    this.size = AppSize.medium,
    super.key,
  });

  /// The icon to render inside the container (its full [AppIcon] config).
  final AppIcon icon;

  /// Fill colour of the container. `null` = transparent.
  final Color? background;

  /// Border colour. When non-null, draws an outline of [borderWidth].
  final Color? borderColor;

  /// Width of the container border (only used when [borderColor] is set).
  final double borderWidth;

  /// Container shape — [AppIconShape.circle] (default) or [AppIconShape.rounded].
  final AppIconShape shape;

  /// Corner radius for [AppIconShape.rounded]. Defaults to [AppRadius.lg].
  /// Ignored for circles.
  final double? radius;

  /// Size tier (Figma `size`): drives both the container box and, unless
  /// [icon] already sets its own `size`, the icon glyph. Defaults to
  /// [AppSize.medium].
  final AppSize size;

  @override
  Widget build(BuildContext context) {
    final isCircle = shape == AppIconShape.circle;
    final spec = AppIconWithContainerStyle.specFor(size);
    final effectiveIcon = icon.size != null
        ? icon
        : AppIcon(
            icon.icon,
            size: spec.iconSize,
            color: icon.color,
            strokeWidth: icon.strokeWidth,
            semanticLabel: icon.semanticLabel,
            badge: icon.badge,
          );

    return Container(
      width: spec.containerSize,
      height: spec.containerSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle
            ? null
            : BorderRadius.circular(radius ?? AppRadius.lg),
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: borderWidth),
      ),
      child: effectiveIcon,
    );
  }
}
